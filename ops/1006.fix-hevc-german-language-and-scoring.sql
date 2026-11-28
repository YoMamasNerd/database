-- ============================================================================
-- Op 1006: Fix HEVC Ban, German-Only Releases, NIMA4K, Bad Dubs & Scoring
--
-- Fixes & improvements for '1080p HDR [Deu]' and '1080p HDR [Eng]':
--   1. HEVC (-999999 -> +5000): Op 384 replaced 'x265 (WEB)' with 'HEVC'
--      (-999999) in the baseline '1080p Quality HDR', so Op 1001's UPDATE
--      missed it and 1080p HDR/DV HEVC WEB-DLs were hard-banned. Setting
--      'HEVC' to +5000 matches H.265/x265/HEVC on non-2160p non-Bluray
--      releases cleanly alongside 'x265 (Bluray)' (+5000) without overlap.
--   2. Not Original or English (remove from '1080p HDR [Deu]'): Inherited
--      from baseline at -999999, which banned German-only releases of
--      non-German originals despite Op 1001 stating English is not mandatory.
--   3. Unban NIMA4K from 'Banned Language Groups': Major German Usenet
--      release group for 1080p/HDR WEB-DLs.
--   4. Add 'German Bad Dubs' (-999999): Ban Mic-Dubbed / Line-Dubbed /
--      CineDub releases (German MD/LD) without false-positiving on titles
--      like 'House MD'.
--   5. Oversized penalty tuning (Op 1003):
--      - Raise thresholds for Dual-Audio / longer content:
--          Movies:   6 GiB -> 10 GiB (10737418240 bytes)
--          Episodes: 2 GiB ->  3 GiB (3221225472 bytes)
--      - Reduce penalty from -200000 to -150000 so an oversized 1080p WEB-DL
--        (860000 - 150000 = 710000) still beats 1080p WEBRip (701000) and
--        720p WEB-DL (660000), while oversized Bluray Tier 1 (885000 -
--        150000 = 735000) still loses to a normal 1080p WEB-DL (860000).
--   6. Lower AV1 score (+10000 -> +1500): Prevent SDR AV1 re-encodes from
--      outranking official Dolby Vision / HDR10+ / AMZN / ATVP WEB-DLs.
--   7. Remove duplicate 'Dolby Atmos' score: 'Atmos' (+400) already covers
--      DDP Atmos; keeping both double-counted Atmos (+800).
-- ============================================================================

-- 1. Flip inherited HEVC (-999999) to +5000 in both custom profiles
DELETE FROM quality_profile_custom_formats
WHERE quality_profile_name IN ('1080p HDR [Deu]', '1080p HDR [Eng]')
  AND custom_format_name = 'HEVC';

INSERT OR REPLACE INTO quality_profile_custom_formats (quality_profile_name, custom_format_name, arr_type, score)
VALUES
  ('1080p HDR [Deu]', 'HEVC', 'radarr', 5000),
  ('1080p HDR [Deu]', 'HEVC', 'sonarr', 5000),
  ('1080p HDR [Eng]', 'HEVC', 'radarr', 5000),
  ('1080p HDR [Eng]', 'HEVC', 'sonarr', 5000);

-- 2. Allow German-only releases in '1080p HDR [Deu]'
DELETE FROM quality_profile_custom_formats
WHERE quality_profile_name = '1080p HDR [Deu]'
  AND custom_format_name = 'Not Original or English';

-- 3. Remove NIMA4K from 'Banned Language Groups'
DELETE FROM condition_patterns
WHERE custom_format_name = 'Banned Language Groups'
  AND condition_name = 'NIMA4K';

DELETE FROM custom_format_conditions
WHERE custom_format_name = 'Banned Language Groups'
  AND name = 'NIMA4K';

-- 4. Create 'German Bad Dubs' Custom Format (MD / LD / MicDubbed / LineDubbed / CineDub)
DELETE FROM quality_profile_custom_formats WHERE custom_format_name = 'German Bad Dubs';
DELETE FROM condition_patterns WHERE custom_format_name = 'German Bad Dubs';
DELETE FROM custom_format_conditions WHERE custom_format_name = 'German Bad Dubs';
DELETE FROM custom_format_tags WHERE custom_format_name = 'German Bad Dubs';
DELETE FROM regular_expressions WHERE name = 'German Bad Dubs';
DELETE FROM custom_formats WHERE name = 'German Bad Dubs';

INSERT INTO tags (name) VALUES ('Language') ON CONFLICT (name) DO NOTHING;

INSERT INTO regular_expressions (name, pattern, description)
VALUES (
  'German Bad Dubs',
  '\b(Mic[ ._-]?Dubbed|Line[ ._-]?Dubbed|Cine[ ._-]?Dub(bed)?|German[ ._-]+(DL[ ._-]+)?(MD|LD)|(MD|LD)[ ._-]+(DL[ ._-]+)?German)\b',
  'Matches German Mic-Dubbed (MD), Line-Dubbed (LD), and CineDub releases without matching titles like House MD.'
);

INSERT INTO custom_formats (name, description)
VALUES (
  'German Bad Dubs',
  'Bans German Mic-Dubbed (MD), Line-Dubbed (LD), and CineDub audio releases.'
);

INSERT INTO custom_format_tags (custom_format_name, tag_name)
VALUES ('German Bad Dubs', 'Language');

INSERT INTO custom_format_conditions (custom_format_name, name, type, arr_type, negate, required)
VALUES ('German Bad Dubs', 'German Bad Dubs', 'release_title', 'all', 0, 1);

INSERT INTO condition_patterns (custom_format_name, condition_name, regular_expression_name)
VALUES ('German Bad Dubs', 'German Bad Dubs', 'German Bad Dubs');

INSERT OR REPLACE INTO quality_profile_custom_formats (quality_profile_name, custom_format_name, arr_type, score)
VALUES
  ('1080p HDR [Deu]', 'German Bad Dubs', 'radarr', -999999),
  ('1080p HDR [Deu]', 'German Bad Dubs', 'sonarr', -999999),
  ('1080p HDR [Eng]', 'German Bad Dubs', 'radarr', -999999),
  ('1080p HDR [Eng]', 'German Bad Dubs', 'sonarr', -999999);

-- 5. Tune Oversized Release thresholds (10 GiB movie / 3 GiB episode) and penalty (-150000)
UPDATE condition_sizes
SET min_bytes = 10737418240
WHERE custom_format_name = 'Penalize Oversized Movie'
  AND condition_name = 'Movie Size Upper Limit';

UPDATE condition_sizes
SET min_bytes = 3221225472
WHERE custom_format_name = 'Penalize Oversized Episode'
  AND condition_name = 'Episode Size Upper Limit';

UPDATE custom_formats
SET description = 'Penalizes movie releases over 10 GiB to counteract Quality Tier bonuses on oversized files.'
WHERE name = 'Penalize Oversized Movie';

UPDATE custom_formats
SET description = 'Penalizes episode releases over 3 GiB to counteract Quality Tier bonuses on oversized files.'
WHERE name = 'Penalize Oversized Episode';

UPDATE quality_profile_custom_formats
SET score = -150000
WHERE quality_profile_name IN ('1080p HDR [Deu]', '1080p HDR [Eng]')
  AND custom_format_name IN ('Penalize Oversized Movie', 'Penalize Oversized Episode');

-- 6. Lower AV1 score from +10000 to +1500
UPDATE quality_profile_custom_formats
SET score = 1500
WHERE quality_profile_name IN ('1080p HDR [Deu]', '1080p HDR [Eng]')
  AND custom_format_name = 'AV1';

-- 7. Remove duplicate 'Dolby Atmos' score (already scored via 'Atmos')
DELETE FROM quality_profile_custom_formats
WHERE quality_profile_name IN ('1080p HDR [Deu]', '1080p HDR [Eng]')
  AND custom_format_name = 'Dolby Atmos';
