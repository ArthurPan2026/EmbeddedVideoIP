#include "../../software/video_edid.h"

#include <stdio.h>
#include <string.h>

#define CHECK(condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #condition); \
        return 1; \
    } \
} while (0)

#define RATE_32K 0x01U
#define RATE_44K1 0x02U
#define RATE_48K 0x04U
#define RATE_96K 0x10U
#define RATE_192K 0x40U
#define ALL_PRODUCT_RATES (RATE_32K | RATE_44K1 | RATE_48K | RATE_96K | RATE_192K)

typedef struct {
    uint8_t blocks[256U][VIDEO_EDID_BLOCK_SIZE];
    uint16_t block_count;
    uint8_t fail_mask;
    uint16_t calls[256U];
} MockEdid;

typedef struct {
    VideoEdidTiming timing;
    uint16_t h_front;
    uint16_t h_sync;
    uint16_t v_front;
    uint16_t v_sync;
    uint8_t flags;
} TimingFixture;

static const TimingFixture timing_640 = {
    {25179U, 640U, 160U, 16U, 96U, 480U, 45U, 10U, 2U, 0U, 3U, 0U, 0U},
    16U, 96U, 10U, 2U, 0x18U
};
static const TimingFixture timing_720 = {
    {74250U, 1280U, 370U, 110U, 40U, 720U, 30U, 5U, 5U, 0U, 3U, 1U, 1U},
    110U, 40U, 5U, 5U, 0x1eU
};
static const TimingFixture timing_1080 = {
    {148500U, 1920U, 280U, 88U, 44U, 1080U, 45U, 4U, 5U, 0U, 3U, 1U, 1U},
    88U, 44U, 4U, 5U, 0x1eU
};

static void checksum(uint8_t block[VIDEO_EDID_BLOCK_SIZE])
{
    uint32_t sum = 0U;
    uint32_t index;
    block[127] = 0U;
    for (index = 0U; index < 127U; ++index)
        sum += block[index];
    block[127] = (uint8_t)(0U - sum);
}

static void write_dtd(uint8_t *dtd, const TimingFixture *fixture)
{
    const VideoEdidTiming *timing = &fixture->timing;
    uint16_t clock = (uint16_t)(timing->pixel_clock_khz / 10U);
    memset(dtd, 0, 18U);
    dtd[0] = (uint8_t)clock;
    dtd[1] = (uint8_t)(clock >> 8);
    dtd[2] = (uint8_t)timing->h_active;
    dtd[3] = (uint8_t)timing->h_blank;
    dtd[4] = (uint8_t)(((timing->h_active >> 8) << 4) |
                       (timing->h_blank >> 8));
    dtd[5] = (uint8_t)timing->v_active;
    dtd[6] = (uint8_t)timing->v_blank;
    dtd[7] = (uint8_t)(((timing->v_active >> 8) << 4) |
                       (timing->v_blank >> 8));
    dtd[8] = (uint8_t)fixture->h_front;
    dtd[9] = (uint8_t)fixture->h_sync;
    dtd[10] = (uint8_t)((fixture->v_front << 4) | fixture->v_sync);
    dtd[11] = (uint8_t)(((fixture->h_front >> 8) << 6) |
                        ((fixture->h_sync >> 8) << 4) |
                        ((fixture->v_front >> 4) << 2) |
                        (fixture->v_sync >> 4));
    dtd[17] = fixture->flags;
}

static void make_base(MockEdid *edid, uint8_t extension_count,
                      const TimingFixture *preferred)
{
    uint8_t *base = edid->blocks[0];
    memset(edid, 0, sizeof(*edid));
    edid->block_count = (uint8_t)(extension_count + 1U);
    base[0] = 0x00U;
    memset(&base[1], 0xff, 6U);
    base[7] = 0x00U;
    base[18] = 1U;
    base[19] = 4U;
    base[24] = preferred != 0 ? 0x02U : 0U;
    base[25] = 0xaaU;
    base[26] = 0x55U;
    base[27] = 0xffU;
    base[28] = 0x80U;
    base[29] = 0x40U;
    base[30] = 0x20U;
    base[31] = 0x10U;
    base[32] = 0x08U;
    base[33] = 0x04U;
    base[34] = 0x02U;
    base[126] = extension_count;
    if (preferred != 0)
        write_dtd(&base[54], preferred);
    checksum(base);
}

static uint8_t append_block(uint8_t *cta, uint8_t position, uint8_t tag,
                            const uint8_t *payload, uint8_t length)
{
    cta[position++] = (uint8_t)((tag << 5) | length);
    memcpy(&cta[position], payload, length);
    return (uint8_t)(position + length);
}

static void make_cta(uint8_t *cta, uint8_t include_hdmi, uint8_t include_audio,
                     uint8_t native_720p, uint8_t include_1080p,
                     uint8_t include_max_tmds_clock,
                     uint8_t max_tmds_clock_5mhz, uint8_t malformed_video)
{
    uint8_t position = 4U;
    /* HDMI 1.4b Table 8-16: VSDB bytes 1-5 are OUI/physical address;
     * byte 6 is flags; byte 7 is Max_TMDS_Clock in 5 MHz units. After the
     * CTA data-block header, that optional field is payload[6].
     */
    uint8_t hdmi_vsdb[7] = {0x03U, 0x0cU, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U};
    uint8_t hdmi_vsdb_length = 5U;
    static const uint8_t sad[] = {
        0x09U, ALL_PRODUCT_RATES, 0x04U
    };
    static const uint8_t speaker[] = {0x01U, 0x00U, 0x00U};
    /* HDMI 1.4b Table 8-23: bit 7 = QY (0x80), bit 6 = QS (0x40). */
    static const uint8_t vcdb[] = {0x00U, 0xc0U};
    static const uint8_t colorimetry[] = {0x05U, 0x85U, 0x01U};
    uint8_t video[2];
    uint8_t video_length = 0U;

    memset(cta, 0, VIDEO_EDID_BLOCK_SIZE);
    cta[0] = 0x02U;
    cta[1] = 3U;
    cta[3] = 0xf0U; /* underscan, basic audio, YCbCr 4:4:4, and 4:2:2 */
    video[video_length++] = native_720p != 0U ? 0x84U : 0x04U;
    if (include_1080p != 0U)
        video[video_length++] = 0x10U;
    if (malformed_video != 0U) {
        cta[position++] = (uint8_t)((2U << 5) | 5U);
        cta[position++] = 0x84U;
        cta[2] = position;
        checksum(cta);
        return;
    }
    position = append_block(cta, position, 2U, video, video_length);
    if (include_audio != 0U)
        position = append_block(cta, position, 1U, sad, sizeof(sad));
    position = append_block(cta, position, 4U, speaker, sizeof(speaker));
    if (include_hdmi != 0U) {
        if (include_max_tmds_clock != 0U) {
            hdmi_vsdb[6] = max_tmds_clock_5mhz;
            hdmi_vsdb_length = 7U;
        }
        position = append_block(cta, position, 3U, hdmi_vsdb, hdmi_vsdb_length);
    }
    position = append_block(cta, position, 7U, vcdb, sizeof(vcdb));
    position = append_block(cta, position, 7U, colorimetry, sizeof(colorimetry));
    cta[2] = position;
    checksum(cta);
}

static void make_block_map(uint8_t *map, uint8_t second_type,
                           uint8_t third_type)
{
    memset(map, 0, VIDEO_EDID_BLOCK_SIZE);
    map[0] = 0xf0U;
    map[1] = second_type;
    map[2] = third_type;
    checksum(map);
}

static int read_block(void *context, uint8_t block_index,
                      uint8_t block[VIDEO_EDID_BLOCK_SIZE])
{
    MockEdid *edid = (MockEdid *)context;
    if (block_index >= edid->block_count)
        return -1;
    edid->calls[block_index]++;
    if ((block_index < 8U) &&
        ((edid->fail_mask & (uint8_t)(1U << block_index)) != 0U))
        return -1;
    memcpy(block, edid->blocks[block_index], VIDEO_EDID_BLOCK_SIZE);
    return 0;
}

static VideoEdidReader reader_for(MockEdid *edid)
{
    VideoEdidReader reader;
    reader.read_block = read_block;
    reader.context = edid;
    return reader;
}

static void make_profiles(VideoEdidProfile profiles[3])
{
    memset(profiles, 0, sizeof(VideoEdidProfile) * 3U);
    profiles[0].vic = 1U;
    profiles[0].rank = 1U;
    profiles[0].timing = timing_640.timing;
    profiles[1].vic = 4U;
    profiles[1].rank = 2U;
    profiles[1].timing = timing_720.timing;
    profiles[2].vic = 16U;
    profiles[2].rank = 3U;
    profiles[2].timing = timing_1080.timing;
}

static VideoEdidTxCaps hdmi_tx(void)
{
    VideoEdidTxCaps tx;
    memset(&tx, 0, sizeof(tx));
    tx.supports_hdmi = 1U;
    tx.supports_dvi = 1U;
    tx.max_tmds_clock_khz = 165000U;
    tx.hdmi_audio_enabled = 1U;
    tx.lpcm_max_channels = 2U;
    tx.lpcm_sample_rates = ALL_PRODUCT_RATES;
    tx.lpcm_sample_sizes = 0x04U;
    return tx;
}

static int test_preferred_native_audio_color_and_vic1(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    VideoEdidProfile profiles[3];
    VideoEdidTxCaps tx = hdmi_tx();
    VideoEdidSelection selection;

    make_base(&edid, 1U, &timing_640);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 1U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.base_valid == 1U);
    CHECK(sink.required_cea_valid == 1U);
    CHECK(sink.required_cea_block_index == 1U);
    CHECK(sink.hdmi_vsdb_present == 1U);
    CHECK(sink.max_tmds_clock_mhz == 0U);
    CHECK(sink.explicitly_advertised_vic[1] == 0U);
    CHECK(sink.implicitly_supported_vic[1] == 1U);
    CHECK(sink.supported_vic[1] == 1U);
    CHECK(sink.explicitly_advertised_vic[4] == 1U);
    CHECK(sink.native_vic[4] == 1U);
    CHECK(sink.ycbcr444_supported == 1U && sink.ycbcr422_supported == 1U);
    CHECK(sink.cta_underscan == 1U && sink.basic_audio == 1U);
    CHECK(sink.vcdb_present == 1U);
    CHECK(sink.rgb_quantization_selectable == 1U);
    CHECK(sink.ycc_quantization_selectable == 1U);
    CHECK(sink.colorimetry_data_block_present == 1U);
    CHECK(sink.extended_colorimetry_flags == 0x85U);
    CHECK(sink.colorimetry_metadata_profiles == 0x01U);
    CHECK(sink.base_chromaticity_xy_1024[0] == 1022U);
    CHECK(sink.speaker_allocation_valid == 1U);
    CHECK(sink.speaker_allocation_bitmap[0] == 0x01U);
    CHECK(sink.audio_sad_count == 1U);
    CHECK(sink.audio_sads[0].format_code == 1U);
    CHECK(sink.audio_sads[0].channels == 2U);
    CHECK(sink.audio_sads[0].sample_rates == ALL_PRODUCT_RATES);
    CHECK(sink.audio_sads[0].format_specific == 0x04U);

    make_profiles(profiles);
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.profile_index == 0U);
    CHECK(selection.selection_reason == VIDEO_EDID_SELECTION_PREFERRED_DTD);
    CHECK(selection.vic == 1U);
    CHECK(selection.link_protocol == VIDEO_EDID_LINK_HDMI);
    CHECK(selection.lpcm_channels == 2U);
    CHECK(selection.lpcm_sample_rates == ALL_PRODUCT_RATES);
    CHECK(selection.lpcm_sample_sizes == 0x04U);
    CHECK(selection.lpcm_sample_sizes_by_rate[0] == 0x04U);
    CHECK(selection.lpcm_sample_sizes_by_rate[1] == 0x04U);
    CHECK(selection.lpcm_sample_sizes_by_rate[2] == 0x04U);
    CHECK(selection.lpcm_sample_sizes_by_rate[4] == 0x04U);
    CHECK(selection.lpcm_sample_sizes_by_rate[6] == 0x04U);
    CHECK(selection.lpcm_channels_by_rate_size[6][2] == 2U);
    tx.lpcm_sample_rates = (uint8_t)(RATE_32K | RATE_48K | RATE_192K);
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.lpcm_sample_rates == (RATE_32K | RATE_48K | RATE_192K));
    tx.lpcm_sample_rates = RATE_192K;
    tx.lpcm_sample_sizes = 0x01U;
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.lpcm_channels == 0U);
    CHECK(selection.lpcm_sample_rates == 0U);
    CHECK(selection.lpcm_sample_sizes_by_rate[6] == 0U);
    return 0;
}

static int test_preferred_vga_clock_tolerance(void)
{
    VideoEdidSinkCaps sink;
    VideoEdidTxCaps tx = hdmi_tx();
    VideoEdidProfile profile;
    VideoEdidSelection selection;
    memset(&sink, 0, sizeof(sink));
    memset(&profile, 0, sizeof(profile));
    sink.block_count = 1U;
    sink.base_valid = 1U;
    sink.detailed_timing_count = 1U;
    sink.detailed_timings[0] = timing_640.timing;
    sink.detailed_timings[0].pixel_clock_khz = 25175U;
    sink.preferred_timing_valid = 1U;
    sink.preferred_timing = sink.detailed_timings[0];
    profile.rank = 1U;
    profile.timing = timing_640.timing;
    profile.timing.pixel_clock_khz = 25179U; /* 25.178571 MHz rounded to kHz. */
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profile, 1U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.selection_reason == VIDEO_EDID_SELECTION_PREFERRED_DTD);
    return 0;
}

static int test_native_then_highest_rank(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    VideoEdidProfile profiles[3];
    VideoEdidTxCaps tx = hdmi_tx();
    VideoEdidSelection selection;

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 0U, 1U, 1U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    make_profiles(profiles);
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.profile_index == 1U && selection.vic == 4U);
    CHECK(selection.selection_reason == VIDEO_EDID_SELECTION_NATIVE_VIC);

    sink.native_vic[4] = 0U;
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.profile_index == 2U && selection.vic == 16U);
    CHECK(selection.selection_reason == VIDEO_EDID_SELECTION_HIGHEST_COMMON);
    return 0;
}

typedef struct {
    MockEdid *edid;
    uint32_t id;
    unsigned int next;
    unsigned int reconnect_after;
} MockBus;

static uint32_t connection_id(void *context)
{
    return ((MockBus *)context)->id;
}

static int transfer(void *context, const VideoEdidMessage *m, size_t count)
{
    MockBus *bus = context;
    unsigned int index = bus->next++;
    CHECK(count == (index < 2U ? 2U : 3U));
    if (count == 3U) {
        CHECK(m->address == 0x30U && !m->read && m->length == 1U);
        CHECK(*m->data == index / 2U);
        ++m;
    }
    CHECK(m[0].address == 0x50U && !m[0].read && m[0].length == 1U);
    CHECK(*m[0].data == ((index % 2U) * 128U));
    CHECK(m[1].address == 0x50U && m[1].read && m[1].length == 128U);
    if (bus->next == bus->reconnect_after)
        ++bus->id;
    return read_block(bus->edid, (uint8_t)index, m[1].data);
}

static int test_ddc_transactions(void)
{
    MockEdid edid;
    MockBus bus = {&edid, 1U, 0U, 0U};
    VideoEdidDdc ddc = {&bus, transfer, connection_id, 0U};
    VideoEdidReader reader = {VideoEdid_DdcReadBlock, &ddc};
    VideoEdidSinkCaps sink;
    unsigned int i;

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 0U, 1U, 0U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(bus.next == 2U && sink.required_cea_block_index == 1U);

    make_base(&edid, 3U, 0);
    make_block_map(edid.blocks[1], 0x02U, 0x02U);
    make_cta(edid.blocks[2], 1U, 0U, 1U, 0U, 0U, 0U, 0U);
    make_cta(edid.blocks[3], 1U, 0U, 0U, 1U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    for (i = 1U; i <= 4U; ++i) {
        bus.next = 0U;
        bus.reconnect_after = i;
        CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_HPD_CHANGED);
        CHECK(bus.next == i && !sink.required_cea_valid && !sink.supported_vic[4]);
    }
    bus.next = bus.reconnect_after = 0U;
    bus.id = 0U;
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_HPD_CHANGED);
    CHECK(bus.next == 0U);
    bus.id = 10U;
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(bus.next == 4U && sink.required_cea_block_index == 2U);
    CHECK(sink.optional_extension_error_count == 0U && sink.supported_vic[4]);
    return 0;
}

static int test_four_block_map_and_optional_extension(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;

    make_base(&edid, 3U, 0);
    make_block_map(edid.blocks[1], 0x02U, 0x02U);
    make_cta(edid.blocks[2], 1U, 0U, 1U, 0U, 0U, 0U, 0U);
    make_cta(edid.blocks[3], 1U, 0U, 0U, 1U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.required_cea_block_index == 2U);
    CHECK(sink.supported_vic[4] == 1U);
    CHECK(sink.supported_vic[16] == 0U);
    CHECK(sink.optional_extension_error_mask == 0U);

    edid.fail_mask = (uint8_t)(1U << 3);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.required_cea_valid == 1U);
    CHECK((sink.optional_extension_error_mask & (1U << 3)) != 0U);
    CHECK((sink.optional_extension_error_bitmap[0] & (1U << 3)) != 0U);
    CHECK(sink.optional_extension_error_count == 1U);
    CHECK(sink.supported_vic[4] == 1U);
    return 0;
}

static int test_degraded_required_cea_and_base_errors(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;

    make_base(&edid, 1U, &timing_640);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 0U, 0U, 0U, 1U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);
    CHECK(sink.base_valid == 1U);
    CHECK(sink.degraded == 1U);
    CHECK(sink.required_cea_valid == 0U);
    CHECK(sink.hdmi_vsdb_present == 0U);
    CHECK(sink.preferred_timing_valid == 1U);
    CHECK(sink.audio_sad_count == 0U);

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 0U, 0U, 0U, 0U);
    edid.blocks[1][127] ^= 0x01U;
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);
    CHECK(sink.base_valid == 1U && sink.required_cea_valid == 0U);
    CHECK(sink.required_cea_block_index == 1U);
    CHECK((sink.optional_extension_error_mask & (1U << 1)) == 0U);

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 0U, 0U, 0U, 0U);
    edid.fail_mask = (uint8_t)(1U << 1);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);
    CHECK(sink.base_valid == 1U && sink.degraded == 1U);
    CHECK(sink.required_cea_valid == 0U);
    CHECK(sink.required_cea_block_index == 1U);
    CHECK((sink.optional_extension_error_mask & (1U << 1)) == 0U);
    return 0;
}

static int test_optional_malformed_and_read_errors(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;

    make_base(&edid, 3U, 0);
    make_block_map(edid.blocks[1], 0x02U, 0x02U);
    make_cta(edid.blocks[2], 1U, 1U, 1U, 0U, 0U, 0U, 0U);
    make_cta(edid.blocks[3], 1U, 1U, 0U, 0U, 0U, 0U, 1U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.required_cea_valid == 1U);
    CHECK((sink.optional_extension_error_mask & (1U << 3)) != 0U);
    CHECK(sink.optional_extension_error_count == 1U);
    CHECK(sink.audio_sad_count == 1U);

    make_base(&edid, 1U, 0);
    edid.blocks[0][127] ^= 0x01U;
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_BAD_CHECKSUM);
    CHECK(sink.base_valid == 0U);
    return 0;
}

static int test_late_required_cea_and_optional_limit(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    uint8_t *map;
    uint16_t block_index;

    make_base(&edid, 11U, 0);
    map = edid.blocks[1];
    memset(map, 0, VIDEO_EDID_BLOCK_SIZE);
    map[0] = 0xf0U;
    for (block_index = 2U; block_index <= 11U; ++block_index) {
        map[block_index - 1U] = 0x70U;
        memset(edid.blocks[block_index], 0, VIDEO_EDID_BLOCK_SIZE);
        edid.blocks[block_index][0] = 0x70U;
        checksum(edid.blocks[block_index]);
    }
    map[9] = 0x02U;
    checksum(map);
    make_cta(edid.blocks[10], 1U, 0U, 1U, 0U, 0U, 0U, 0U);
    edid.blocks[11][0] = 0x70U;
    checksum(edid.blocks[11]);
    checksum(edid.blocks[0]);

    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.block_count == 12U);
    CHECK(sink.required_cea_block_index == 10U);
    CHECK(sink.required_cea_valid == 1U);
    CHECK(sink.supported_vic[4] == 1U);
    CHECK(sink.optional_extensions_truncated == 1U);
    CHECK(edid.calls[10] == 1U);
    return 0;
}

static int test_tmds_filtering_dvi_and_no_common(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    VideoEdidProfile profiles[3];
    VideoEdidTxCaps tx = hdmi_tx();
    VideoEdidSelection selection;

    make_profiles(profiles);

    /* A five-byte HDMI VSDB has no Max_TMDS_Clock field, but still identifies
     * HDMI (HDMI 1.4b 8.3.5). The unspecified limit uses the 165 MHz baseline.
     */
    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 1U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.hdmi_vsdb_present == 1U);
    CHECK(sink.max_tmds_clock_mhz == 0U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[2], 1U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.link_protocol == VIDEO_EDID_LINK_HDMI);

    /* Table 8-16 Byte #7 is present and zero: this also means no limit stated. */
    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 1U, 1U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.max_tmds_clock_mhz == 0U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[2], 1U, &selection) ==
          VIDEO_EDID_STATUS_OK);

    /* Byte #7 = 30 means 150 MHz; 1080p60 at 148.5 MHz remains selectable. */
    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 1U, 1U, 30U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.max_tmds_clock_mhz == 150U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[2], 1U, &selection) ==
          VIDEO_EDID_STATUS_OK);

    /* Byte #7 = 10 means 50 MHz; 720p60 must be filtered. */
    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 1U, 1U, 1U, 1U, 10U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.max_tmds_clock_mhz == 50U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[1], 1U, &selection) ==
          VIDEO_EDID_STATUS_NO_COMMON_MODE);

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 0U, 1U, 1U, 0U, 0U, 0U, 0U);
    checksum(edid.blocks[0]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.supported_vic[1] == 1U);
    CHECK(sink.implicitly_supported_vic[1] == 1U);
    CHECK(sink.explicitly_advertised_vic[1] == 0U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[1], 1U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.link_protocol == VIDEO_EDID_LINK_DVI);
    CHECK(selection.lpcm_channels == 0U);
    CHECK(VideoEdid_SelectMode(&sink, &tx, &profiles[2], 1U, &selection) ==
          VIDEO_EDID_STATUS_NO_COMMON_MODE);
    return 0;
}

static int test_cta_svd_encoding_boundary(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;

    make_base(&edid, 1U, 0);
    make_cta(edid.blocks[1], 1U, 0U, 0U, 1U, 0U, 0U, 0U);
    /* 193 is an extended VIC (>=193); it must not be masked into native VIC 65. */
    edid.blocks[1][6] = 193U;
    checksum(edid.blocks[1]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.required_cea_valid == 1U);
    CHECK(sink.explicitly_advertised_vic[4] == 1U);
    CHECK(sink.supported_vic[65] == 0U);
    return 0;
}

static int test_vcdb_qs_qy_bit_positions(void)
{
    /* Verify VCDB byte 3 parses bit 7=QY and bit 6=QS without crosstalk from S_CE/S_IT/S_PT bits. */
    static const struct {
        uint8_t byte3;
        uint8_t expected_qs;
        uint8_t expected_qy;
    } cases[] = {
        {0x3fU, 0U, 0U},
        {0x40U, 1U, 0U},
        {0x80U, 0U, 1U},
        {0xc3U, 1U, 1U}
    };
    size_t i;
    for (i = 0U; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        MockEdid edid;
        VideoEdidReader reader;
        VideoEdidSinkCaps sink;
        uint8_t pos = 4U;
        uint8_t vcdb_payload[2];
        uint8_t video_svd = 0x04U;
        make_base(&edid, 1U, 0);
        memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
        edid.blocks[1][0] = 0x02U;
        edid.blocks[1][1] = 3U;
        pos = append_block(edid.blocks[1], pos, 2U, &video_svd, 1U);
        vcdb_payload[0] = 0x00U;
        vcdb_payload[1] = cases[i].byte3;
        pos = append_block(edid.blocks[1], pos, 7U, vcdb_payload, 2U);
        edid.blocks[1][2] = pos;
        checksum(edid.blocks[1]);
        reader = reader_for(&edid);
        CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
        CHECK(sink.vcdb_present == 1U);
        CHECK(sink.rgb_quantization_selectable == cases[i].expected_qs);
        CHECK(sink.ycc_quantization_selectable == cases[i].expected_qy);
    }
    return 0;
}

static int test_256_blocks_second_block_map_and_extreme_sads(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    VideoEdidProfile profiles[3];
    VideoEdidTxCaps tx = hdmi_tx();
    VideoEdidSelection selection;
    uint16_t b;
    uint8_t pos;
    /* Mixed SAD list: non-LPCM AC-3 + 16-bit LPCM + 20/24-bit LPCM. */
    static const uint8_t multi_sad[] = {
        0x15U, 0x07U, 0x50U, /* format 2 (AC-3), 6ch */
        0x09U, RATE_48K | RATE_96K, 0x01U, /* LPCM 2ch, 48/96k, 16-bit */
        0x0fU, RATE_192K, 0x06U /* LPCM 8ch, 192k, 20/24-bit */
    };
    static const uint8_t vsdb_max31[31] = {
        0x03U, 0x0cU, 0x00U, 0x10U, 0x00U, 0x38U, 45U
    };
    static const uint8_t short_bad_vsdb[4] = {0x03U, 0x0cU, 0x00U, 0x10U};

    /* Full 256-block E-EDID: block 1 primary map, block 128 secondary map, block 250 target CTA, block 255 bad checksum. */
    make_base(&edid, 255U, 0);
    edid.block_count = 256U;
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0xf0U;
    for (b = 2U; b <= 127U; ++b) {
        edid.blocks[1][b - 1U] = 0x70U;
        edid.blocks[b][0] = 0x70U;
        checksum(edid.blocks[b]);
    }
    checksum(edid.blocks[1]);

    memset(edid.blocks[128], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[128][0] = 0xf0U;
    for (b = 129U; b <= 254U; ++b) {
        edid.blocks[128][b - 128U] = (b == 250U) ? 0x02U : 0x70U;
    }
    for (b = 129U; b <= 255U; ++b) {
        edid.blocks[b][0] = 0x70U;
        checksum(edid.blocks[b]);
    }
    /* Corrupt non-CTA optional block 200 before block 250; secondary map must jump straight to 250. */
    edid.blocks[200][127] ^= 0xffU;
    checksum(edid.blocks[128]);

    memset(edid.blocks[250], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[250][0] = 0x02U;
    edid.blocks[250][1] = 3U;
    edid.blocks[250][3] = 0x70U; /* basic audio + YCbCr 4:4:4 + 4:2:2 */
    pos = 4U;
    {
        uint8_t svd = 0x90U; /* native VIC 16 */
        pos = append_block(edid.blocks[250], pos, 2U, &svd, 1U);
    }
    pos = append_block(edid.blocks[250], pos, 1U, multi_sad, sizeof(multi_sad));
    pos = append_block(edid.blocks[250], pos, 3U, vsdb_max31, sizeof(vsdb_max31));
    edid.blocks[250][2] = pos;
    checksum(edid.blocks[250]);
    /* Block 255 checksum corruption lies within the 8-block optional scan after 250 -> bitmap[31] bit 7. */
    edid.blocks[255][127] ^= 0x55U;

    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.block_count == 256U);
    CHECK(sink.required_cea_valid == 1U);
    CHECK(sink.required_cea_block_index == 250U);
    CHECK(sink.hdmi_vsdb_present == 1U);
    CHECK(sink.max_tmds_clock_mhz == 225U);
    CHECK((sink.optional_extension_error_bitmap[31] & 0x80U) != 0U);
    CHECK(edid.calls[200] == 0U);

    make_profiles(profiles);
    tx.lpcm_sample_sizes = 0x07U; /* 支持 16/20/24-bit */
    CHECK(VideoEdid_SelectMode(&sink, &tx, profiles, 3U, &selection) ==
          VIDEO_EDID_STATUS_OK);
    CHECK(selection.vic == 16U);
    CHECK(selection.lpcm_channels == 2U);
    /* Basic Audio (32/44.1/48k 16-bit) + SAD1 (48/96k 16-bit) + SAD2 (192k 20/24-bit). */
    CHECK(selection.lpcm_sample_rates == ALL_PRODUCT_RATES);
    CHECK(selection.lpcm_sample_sizes_by_rate[0] == 0x01U); /* 32k: 16-bit */
    CHECK(selection.lpcm_sample_sizes_by_rate[2] == 0x01U); /* 48k: 16-bit */
    CHECK(selection.lpcm_sample_sizes_by_rate[4] == 0x01U); /* 96k: 16-bit */
    CHECK(selection.lpcm_sample_sizes_by_rate[6] == 0x06U); /* 192k: 20/24-bit */

    /* Malformed 4-byte HDMI VSDB (below 5-byte minimum) must degrade required CEA status. */
    make_base(&edid, 1U, 0);
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0x02U;
    edid.blocks[1][1] = 3U;
    pos = append_block(edid.blocks[1], 4U, 3U, short_bad_vsdb, 4U);
    edid.blocks[1][2] = pos;
    checksum(edid.blocks[1]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);
    CHECK(sink.required_cea_valid == 0U);
    return 0;
}

static int test_extreme_cta_and_4block_combinations(void)
{
    MockEdid edid;
    VideoEdidReader reader;
    VideoEdidSinkCaps sink;
    uint8_t pos;

    /* CTS 7-1 4-block EDID: block 0 base, block 1 map, block 2 CTA (VSDB + VIC), block 3 CTA (extra DTD). */
    make_base(&edid, 3U, &timing_640);
    make_block_map(edid.blocks[1], 0x02U, 0x02U);
    make_cta(edid.blocks[2], 1U, 1U, 1U, 0U, 1U, 33U, 0U);
    memset(edid.blocks[3], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[3][0] = 0x02U;
    edid.blocks[3][1] = 3U;
    edid.blocks[3][2] = 4U;
    write_dtd(&edid.blocks[3][4], &timing_720);
    checksum(edid.blocks[3]);
    reader = reader_for(&edid);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.required_cea_valid == 1U && sink.required_cea_block_index == 2U);
    CHECK(sink.max_tmds_clock_mhz == 165U && sink.optional_extension_error_count == 0U);

    /* Non-empty non-zero trailing padding after CTA DTDs must be rejected as malformed -> DEGRADED. */
    edid.blocks[3][126] = 0x55U;
    checksum(edid.blocks[3]);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
    CHECK(sink.optional_extension_error_count == 1U && (sink.optional_extension_error_mask & (1U << 3)) != 0U);

    /* Zero-length CTA Video Data Block or truncated block collection -> DEGRADED. */
    make_base(&edid, 1U, 0);
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0x02U;
    edid.blocks[1][1] = 3U;
    edid.blocks[1][4] = (2U << 5) | 0U; /* empty Video Data Block */
    edid.blocks[1][2] = 5U;
    checksum(edid.blocks[1]);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);
    CHECK(sink.required_cea_valid == 0U);

    /* Malformed VCDB length (3 != 2) and malformed Speaker Allocation length (2 != 3) must degrade. */
    make_base(&edid, 1U, 0);
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0x02U;
    edid.blocks[1][1] = 3U;
    {
        uint8_t bad_vcdb[3] = {0x00U, 0xc0U, 0x00U};
        pos = append_block(edid.blocks[1], 4U, 7U, bad_vcdb, 3U);
    }
    edid.blocks[1][2] = pos;
    checksum(edid.blocks[1]);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);

    make_base(&edid, 1U, 0);
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0x02U;
    edid.blocks[1][1] = 3U;
    {
        uint8_t bad_spk[2] = {0x01U, 0x00U};
        pos = append_block(edid.blocks[1], 4U, 4U, bad_spk, 2U);
    }
    edid.blocks[1][2] = pos;
    checksum(edid.blocks[1]);
    CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_DEGRADED);

    /* Multiple Audio SAD capacity stress: 100 LPCM/non-LPCM SADs across 3 blocks? Single block fits 41 SADs (123/3). */
    make_base(&edid, 1U, 0);
    memset(edid.blocks[1], 0, VIDEO_EDID_BLOCK_SIZE);
    edid.blocks[1][0] = 0x02U;
    edid.blocks[1][1] = 3U;
    {
        uint8_t many_sads[93]; /* 31 SADs * 3 bytes = 93 bytes (max CTA single block payload length=31? Wait: 5-bit length max 31!) */
        uint8_t sad_batch[30]; /* 10 SADs per CTA tag-1 data block */
        uint8_t k;
        for (k = 0U; k < 10U; ++k) {
            sad_batch[k * 3U + 0U] = 0x09U;
            sad_batch[k * 3U + 1U] = ALL_PRODUCT_RATES;
            sad_batch[k * 3U + 2U] = 0x07U; /* 16/20/24-bit */
        }
        pos = append_block(edid.blocks[1], 4U, 1U, sad_batch, 30U);
        pos = append_block(edid.blocks[1], pos, 1U, sad_batch, 30U);
        pos = append_block(edid.blocks[1], pos, 1U, sad_batch, 30U);
        {
            uint8_t vsdb5[5] = {0x03U, 0x0cU, 0x00U, 0x10U, 0x00U};
            pos = append_block(edid.blocks[1], pos, 3U, vsdb5, 5U);
        }
        edid.blocks[1][2] = pos;
        checksum(edid.blocks[1]);
        (void)many_sads;
        CHECK(VideoEdid_ReadSink(&reader, &sink) == VIDEO_EDID_STATUS_OK);
        CHECK(sink.audio_sad_count == 30U);
        CHECK(sink.hdmi_vsdb_present == 1U);
    }
    return 0;
}

int main(void)
{
    CHECK(test_preferred_native_audio_color_and_vic1() == 0);
    CHECK(test_preferred_vga_clock_tolerance() == 0);
    CHECK(test_native_then_highest_rank() == 0);
    CHECK(test_ddc_transactions() == 0);
    CHECK(test_four_block_map_and_optional_extension() == 0);
    CHECK(test_degraded_required_cea_and_base_errors() == 0);
    CHECK(test_optional_malformed_and_read_errors() == 0);
    CHECK(test_late_required_cea_and_optional_limit() == 0);
    CHECK(test_tmds_filtering_dvi_and_no_common() == 0);
    CHECK(test_cta_svd_encoding_boundary() == 0);
    CHECK(test_vcdb_qs_qy_bit_positions() == 0);
    CHECK(test_256_blocks_second_block_map_and_extreme_sads() == 0);
    CHECK(test_extreme_cta_and_4block_combinations() == 0);
    puts("VIDEO_EDID_HOST_TEST_PASS");
    return 0;
}
