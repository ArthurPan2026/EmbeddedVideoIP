#include "../../software/video_out.h"

#include <stdio.h>
#include <string.h>

#define CHECK(condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #condition); \
        return 1; \
    } \
} while (0)

#define REG_CONTROL 0x00U
#define REG_INPUT_SIZE 0x04U

typedef struct {
    uint32_t regs[7];
    uint32_t writes;
    uint32_t commits;
} FakeIo;

static uint32_t fake_read(void *context, uint32_t offset)
{
    FakeIo *fake = (FakeIo *)context;
    return fake->regs[offset / 4U];
}

static void fake_write(void *context, uint32_t offset, uint32_t value)
{
    FakeIo *fake = (FakeIo *)context;
    fake->regs[offset / 4U] = value;
    fake->writes++;
    if (offset == REG_CONTROL && (value & (1U << 7)) != 0U)
        fake->commits++;
}

static int read_fail(void *context, uint8_t block_index,
                     uint8_t block[VIDEO_EDID_BLOCK_SIZE])
{
    uint32_t *calls = (uint32_t *)context;
    (void)block_index;
    (void)block;
    (*calls)++;
    return -1;
}

static VideoOutIo io_for(FakeIo *fake)
{
    VideoOutIo io;
    io.read_reg = fake_read;
    io.write_reg = fake_write;
    io.context = fake;
    return io;
}

static VideoOutBuildCapabilities all_modes(void)
{
    VideoOutBuildCapabilities caps;
    memset(&caps, 0, sizeof(caps));
    caps.output_mode_mask = 0x0fU;
    caps.max_tmds_clock_khz = 165000U;
    caps.hdmi_audio_enabled = 1U;
    caps.lpcm_max_channels = 2U;
    caps.lpcm_sample_rates = 0x7fU;
    caps.lpcm_sample_sizes = 0x07U;
    return caps;
}

static VideoEdidTxCaps tx_caps(void)
{
    VideoEdidTxCaps tx;
    memset(&tx, 0, sizeof(tx));
    tx.supports_hdmi = 1U;
    tx.supports_dvi = 1U;
    tx.max_tmds_clock_khz = 165000U;
    tx.hdmi_audio_enabled = 1U;
    tx.lpcm_max_channels = 2U;
    tx.lpcm_sample_rates = 0x7fU;
    tx.lpcm_sample_sizes = 0x07U;
    return tx;
}

static void make_sink(VideoEdidSinkCaps *sink, uint8_t hdmi)
{
    memset(sink, 0, sizeof(*sink));
    sink->block_count = 1U;
    sink->base_valid = 1U;
    sink->supported_vic[1] = 1U;
    sink->supported_vic[4] = 1U;
    sink->supported_vic[34] = 1U;
    sink->supported_vic[16] = 1U;
    sink->hdmi_vsdb_present = hdmi;
    sink->max_tmds_clock_mhz = 165U;
    if (hdmi) {
        sink->ycbcr444_supported = 1U;
        sink->audio_sad_count = 1U;
        sink->audio_sads[0].format_code = 1U;
        sink->audio_sads[0].channels = 2U;
        sink->audio_sads[0].sample_rates = 0x7fU;
        sink->audio_sads[0].format_specific = 0x07U;
    }
}

static int test_mode_mask_intersection(void)
{
    VideoEdidSinkCaps sink;
    VideoEdidTxCaps tx = tx_caps();
    VideoOutBuildCapabilities caps = all_modes();
    uint32_t state;

    make_sink(&sink, 1U);
    for (state = 0U; state < 8U; ++state) {
        VideoEdidSelection selection;
        uint8_t expected_mask = (uint8_t)(1U |
            ((state & 1U) ? VIDEO_OUT_MODE_VIC_4_MASK : 0U) |
            ((state & 2U) ? VIDEO_OUT_MODE_VIC_34_MASK : 0U) |
            ((state & 4U) ? VIDEO_OUT_MODE_VIC_16_MASK : 0U));
        uint8_t expected_vic = (state & 4U) ? 16U :
                               (state & 2U) ? 34U :
                               (state & 1U) ? 4U : 1U;
        caps.output_mode_mask = expected_mask;
        CHECK(VideoOut_SelectEdidMode(&sink, &tx, &caps, &selection) ==
              VIDEO_EDID_STATUS_OK);
        CHECK(selection.vic == expected_vic);
        CHECK(selection.link_protocol == VIDEO_EDID_LINK_HDMI);
        CHECK(selection.profile_index < 4U);
    }

    /* A valid EDID without HDMI VSDB is a normal DVI sink. */
    make_sink(&sink, 0U);
    caps = all_modes();
    CHECK(VideoOut_SelectEdidMode(&sink, &tx, &caps, &(VideoEdidSelection){0}) ==
          VIDEO_EDID_STATUS_OK);
    {
        VideoEdidSelection selection;
        CHECK(VideoOut_SelectEdidMode(&sink, &tx, &caps, &selection) ==
              VIDEO_EDID_STATUS_OK);
        CHECK(selection.link_protocol == VIDEO_EDID_LINK_DVI);
        CHECK(selection.lpcm_channels == 0U);
    }

    /* A DVI-only build treats even an HDMI VSDB sink as a DVI link. */
    make_sink(&sink, 1U);
    caps.dvi_only = 1U;
    caps.hdmi_audio_enabled = 0U;
    {
        VideoEdidSelection selection;
        CHECK(VideoOut_SelectEdidMode(&sink, &tx, &caps, &selection) ==
              VIDEO_EDID_STATUS_OK);
        CHECK(selection.link_protocol == VIDEO_EDID_LINK_DVI);
        CHECK(selection.lpcm_channels == 0U);
    }
    return 0;
}

static int test_build_capability_readback(void)
{
    FakeIo fake;
    VideoOutIo io;
    VideoOutBuildCapabilities caps;
    memset(&fake, 0, sizeof(fake));
    io = io_for(&fake);
    fake.regs[0x08U / 4U] = (0x0fU << 6) | (1U << 21) | (3U << 22);
    CHECK(VideoOut_GetBuildCapabilities(&io, &caps) == 0);
    CHECK(caps.output_mode_mask == 0x0fU);
    CHECK(caps.dvi_only == 0U);
    CHECK(caps.hdmi_audio_enabled == 1U);
    CHECK(caps.lpcm_sample_rates == 0x10U);
    CHECK(caps.lpcm_sample_sizes == 0x04U);

    fake.regs[0x08U / 4U] = (0x03U << 6) | (1U << 10);
    CHECK(VideoOut_GetBuildCapabilities(&io, &caps) == 0);
    CHECK(caps.output_mode_mask == 0x03U);
    CHECK(caps.dvi_only == 1U);
    CHECK(caps.hdmi_audio_enabled == 0U);
    return 0;
}

static int test_atomic_mode_configuration(void)
{
    FakeIo fake;
    VideoOutIo io;
    VideoOutBuildCapabilities caps = all_modes();
    VideoEdidSelection selection;
    memset(&fake, 0, sizeof(fake));
    memset(&selection, 0, sizeof(selection));
    io = io_for(&fake);
    selection.vic = 34U;
    selection.link_protocol = VIDEO_EDID_LINK_HDMI;
    selection.ycbcr444_supported = 1U;
    selection.lpcm_channels = 2U;
    selection.lpcm_sample_rates = 0x7fU;
    selection.lpcm_sample_sizes = 0x07U;

    CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 1920U, 1080U,
                                 VIDEO_OUT_COLOR_YCBCR444, 1U, 0U, 1U) == 0);
    CHECK(fake.regs[REG_INPUT_SIZE / 4U] == ((1080U << 16) | 1920U));
    CHECK(fake.commits == 1U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 7)) != 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 3)) != 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 4)) != 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 5)) != 0U);

    {
        uint32_t before_writes = fake.writes;
        CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 1280U, 720U,
                                     VIDEO_OUT_COLOR_RGB, 0U, 0U, 1U) != 0);
        CHECK(fake.writes == before_writes);
    }
    selection.vic = 4U;
    CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 1280U, 720U,
                                 VIDEO_OUT_COLOR_RGB, 0U, 0U, 1U) == 0);
    CHECK(fake.commits == 2U);

    caps.dvi_only = 1U;
    caps.hdmi_audio_enabled = 0U;
    selection.link_protocol = VIDEO_EDID_LINK_DVI;
    CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 1280U, 720U,
                                 VIDEO_OUT_COLOR_YCBCR444, 0U, 0U, 1U) != 0);
    CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 1280U, 720U,
                                 VIDEO_OUT_COLOR_RGB, 0U, 0U, 1U) == 0);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 3)) == 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 4)) == 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 5)) == 0U);
    CHECK((fake.regs[REG_CONTROL / 4U] & (1U << 6)) != 0U);
    return 0;
}

static int test_force_dvi_safe_from_all_modes(void)
{
    const uint32_t hdmi_control = (1U << 0) | (1U << 3) | (1U << 4) | (1U << 5);
    const uint32_t dvi_safe_control = (1U << 0) | (1U << 6) | (1U << 7);

    for (uint32_t mode = 0U; mode < 4U; ++mode) {
        FakeIo fake;
        VideoOutIo io;
        memset(&fake, 0, sizeof(fake));
        io = io_for(&fake);
        fake.regs[REG_CONTROL / 4U] = hdmi_control | (mode << 1);
        fake.regs[REG_INPUT_SIZE / 4U] = (1080U << 16) | 1920U;
        CHECK(VideoOut_ForceDviSafe(&io) == 0);
        CHECK(fake.regs[REG_CONTROL / 4U] == dvi_safe_control);
        CHECK(fake.regs[REG_INPUT_SIZE / 4U] == ((480U << 16) | 640U));
        CHECK(fake.writes == 2U && fake.commits == 1U);
    }
    return 0;
}

static int test_hpd_and_three_retry_fallback(void)
{
    FakeIo fake;
    VideoOutIo io;
    VideoOutConnection connection;
    VideoEdidReader reader;
    VideoEdidTxCaps tx = tx_caps();
    VideoOutBuildCapabilities caps = all_modes();
    VideoEdidSelection selection;
    uint32_t calls = 0U;
    memset(&fake, 0, sizeof(fake));
    memset(&reader, 0, sizeof(reader));
    io = io_for(&fake);
    reader.read_block = read_fail;
    reader.context = &calls;
    VideoOut_ConnectionInit(&connection);

    CHECK(VideoOut_UpdateConnection(&io, 0U, &reader, &tx, &caps,
                                    &connection, &selection) ==
          VIDEO_OUT_POLICY_DISCONNECTED);
    CHECK(calls == 0U && fake.commits == 0U);
    CHECK(VideoOut_UpdateConnection(&io, 1U, &reader, &tx, &caps,
                                    &connection, &selection) ==
          VIDEO_OUT_POLICY_RETRYING);
    CHECK(fake.commits == 1U); /* DVI-safe before EDID discovery. */
    CHECK(VideoOut_UpdateConnection(&io, 1U, &reader, &tx, &caps,
                                    &connection, &selection) ==
          VIDEO_OUT_POLICY_RETRYING);
    CHECK(VideoOut_UpdateConnection(&io, 1U, &reader, &tx, &caps,
                                    &connection, &selection) ==
          VIDEO_OUT_POLICY_DVI_FALLBACK);
    CHECK(selection.vic == 1U);
    CHECK(selection.link_protocol == VIDEO_EDID_LINK_DVI);
    CHECK(connection.fallback_active == 1U);
    CHECK(fake.commits == 2U); /* Force DVI-safe on the observable read fault. */
    CHECK(VideoOut_ConfigureMode(&io, &selection, &caps, 640U, 480U,
                                 VIDEO_OUT_COLOR_RGB, 0U, 1U, 1U) == 0);
    CHECK(fake.commits == 3U);

    CHECK(VideoOut_UpdateConnection(&io, 0U, &reader, &tx, &caps,
                                    &connection, &selection) ==
          VIDEO_OUT_POLICY_DISCONNECTED);
    CHECK((fake.regs[REG_CONTROL / 4U] & 1U) == 0U);
    CHECK(connection.fallback_active == 0U);
    CHECK(connection.retry_count == 0U);
    {
        uint32_t disconnected_calls = calls;
        uint32_t disconnected_commits = fake.commits;
        CHECK(VideoOut_UpdateConnection(&io, 0U, &reader, &tx, &caps,
                                        &connection, &selection) ==
              VIDEO_OUT_POLICY_DISCONNECTED);
        CHECK(calls == disconnected_calls && fake.commits == disconnected_commits);
        CHECK(VideoOut_UpdateConnection(&io, 1U, &reader, &tx, &caps,
                                        &connection, &selection) ==
              VIDEO_OUT_POLICY_RETRYING);
        CHECK(calls == disconnected_calls + 1U);
        CHECK(fake.commits == disconnected_commits + 1U);
        CHECK(connection.retry_count == 1U && connection.fallback_active == 0U);
    }
    return 0;
}

int main(void)
{
    if (test_mode_mask_intersection() != 0)
        return 1;
    if (test_build_capability_readback() != 0)
        return 1;
    if (test_atomic_mode_configuration() != 0)
        return 1;
    if (test_force_dvi_safe_from_all_modes() != 0)
        return 1;
    if (test_hpd_and_three_retry_fallback() != 0)
        return 1;
    puts("VIDEO_OUT_HOST_TEST_PASS");
    return 0;
}
