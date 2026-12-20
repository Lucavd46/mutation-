-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateExtension
CREATE EXTENSION IF NOT EXISTS "vector";

-- CreateEnum
CREATE TYPE "user_role" AS ENUM ('USER', 'OFFICIAL', 'MODERATOR', 'ADMIN');

-- CreateEnum
CREATE TYPE "user_status" AS ENUM ('ACTIVE', 'SUSPENDED', 'PENDING_DELETION');

-- CreateEnum
CREATE TYPE "auth_provider" AS ENUM ('EMAIL', 'APPLE', 'GOOGLE');

-- CreateEnum
CREATE TYPE "garment_family" AS ENUM ('TOP', 'OUTERWEAR', 'BOTTOM', 'FOOTWEAR', 'ACCESSORY');

-- CreateEnum
CREATE TYPE "garment_source" AS ENUM ('CATALOG', 'USER_UPLOAD');

-- CreateEnum
CREATE TYPE "garment_status" AS ENUM ('ACTIVE', 'HIDDEN', 'VISUAL_WITHDRAWN', 'MODERATED');

-- CreateEnum
CREATE TYPE "license_source" AS ENUM ('IN_HOUSE', 'USER_GRANT', 'PARTNER_FEED', 'PUBLIC_DOMAIN');

-- CreateEnum
CREATE TYPE "upload_kind" AS ENUM ('GARMENT_CUTOUT', 'AVATAR', 'BANNER', 'OUTFIT_RENDER', 'LINEAGE_EXPORT', 'COLLECTION_COVER');

-- CreateEnum
CREATE TYPE "upload_status" AS ENUM ('PENDING', 'PROCESSING', 'READY', 'REJECTED');

-- CreateEnum
CREATE TYPE "outfit_status" AS ENUM ('PUBLISHED', 'HIDDEN', 'GHOST');

-- CreateEnum
CREATE TYPE "ghost_reason" AS ENUM ('AUTHOR_DELETED_OUTFIT', 'ACCOUNT_DELETED', 'MODERATED');

-- CreateEnum
CREATE TYPE "outfit_visibility" AS ENUM ('PUBLIC', 'FOLLOWERS');

-- CreateEnum
CREATE TYPE "mutation_policy" AS ENUM ('OPEN', 'FOLLOWERS_ONLY', 'CLOSED');

-- CreateEnum
CREATE TYPE "outfit_origin" AS ENUM ('ORGANIC', 'DAILY_DROP', 'BATTLE', 'EDITORIAL', 'ONBOARDING');

-- CreateEnum
CREATE TYPE "follow_status" AS ENUM ('ACCEPTED', 'PENDING');

-- CreateEnum
CREATE TYPE "critique_tag" AS ENUM ('SILHOUETTE', 'PALETTE', 'AUDACE', 'COHERENCE', 'PROPORTIONS', 'TEXTURES', 'LAYERING', 'ACCESSOIRES', 'ORIGINALITE', 'REFERENCE_CULTURE', 'PIECE_FORTE', 'MUTATION_LISIBLE');

-- CreateEnum
CREATE TYPE "comment_status" AS ENUM ('VISIBLE', 'PENDING_REVIEW', 'REMOVED');

-- CreateEnum
CREATE TYPE "collection_visibility" AS ENUM ('PRIVATE', 'PUBLIC');

-- CreateEnum
CREATE TYPE "challenge_kind" AS ENUM ('DAILY_DROP', 'GRAND_ARBRE', 'SPONSORED');

-- CreateEnum
CREATE TYPE "challenge_status" AS ENUM ('SCHEDULED', 'LIVE', 'CLOSED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "battle_kind" AS ENUM ('OPEN', 'DUEL', 'DAILY_DROP_VOTE');

-- CreateEnum
CREATE TYPE "battle_seed_type" AS ENUM ('OUTFIT', 'GARMENT', 'CHAOS');

-- CreateEnum
CREATE TYPE "battle_status" AS ENUM ('DRAFT', 'SUBMISSION', 'VOTING', 'TALLYING', 'REVEALED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "vote_outcome" AS ENUM ('A', 'B', 'TIE', 'SKIP');

-- CreateEnum
CREATE TYPE "notification_type" AS ENUM ('OUTFIT_MUTATED', 'LINEAGE_MILESTONE', 'PIECE_SURVIVAL', 'NEW_FOLLOWER', 'FOLLOW_REQUEST', 'LIKES_GROUPED', 'CRITIQUE_RECEIVED', 'HERITAGE_THANKS', 'DAILY_DROP_LIVE', 'MISSION_AVAILABLE', 'ACHIEVEMENT_UNLOCKED', 'LEVEL_UP', 'BATTLE_CHALLENGE', 'BATTLE_RESULT', 'COMMENT_RECEIVED', 'MODERATION_NOTICE', 'SYSTEM');

-- CreateEnum
CREATE TYPE "report_target_type" AS ENUM ('USER', 'OUTFIT', 'GARMENT', 'COMMENT', 'COLLECTION');

-- CreateEnum
CREATE TYPE "report_reason" AS ENUM ('NUDITY', 'HATE', 'HARASSMENT', 'SPAM', 'IMPERSONATION', 'IP_INFRINGEMENT', 'MINOR_SAFETY', 'SELF_HARM', 'OTHER');

-- CreateEnum
CREATE TYPE "report_status" AS ENUM ('OPEN', 'IN_REVIEW', 'ACTIONED', 'DISMISSED');

-- CreateEnum
CREATE TYPE "mission_period" AS ENUM ('DAILY', 'WEEKLY');

-- CreateEnum
CREATE TYPE "ranking_board" AS ENUM ('RATING', 'INFLUENCE', 'DAILY_DROP');

-- CreateEnum
CREATE TYPE "device_platform" AS ENUM ('ANDROID', 'IOS');

-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL,
    "email" TEXT,
    "email_verified_at" TIMESTAMPTZ(3),
    "password_hash" TEXT,
    "birth_date" DATE NOT NULL,
    "role" "user_role" NOT NULL DEFAULT 'USER',
    "status" "user_status" NOT NULL DEFAULT 'ACTIVE',
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "terms_version" TEXT NOT NULL,
    "terms_accepted_at" TIMESTAMPTZ(3) NOT NULL,
    "phone_verified_at" TIMESTAMPTZ(3),
    "last_active_at" TIMESTAMPTZ(3),
    "deletion_requested_at" TIMESTAMPTZ(3),
    "deletion_scheduled_for" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "auth_identities" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "provider" "auth_provider" NOT NULL,
    "provider_user_id" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "auth_identities_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sessions" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "family_id" UUID NOT NULL,
    "token_hash" TEXT NOT NULL,
    "user_agent" TEXT,
    "country_code" CHAR(2),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "last_used_at" TIMESTAMPTZ(3),
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "revoked_at" TIMESTAMPTZ(3),
    "replaced_by_id" UUID,

    CONSTRAINT "sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "push_devices" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "platform" "device_platform" NOT NULL,
    "push_token" TEXT NOT NULL,
    "locale" TEXT,
    "timezone" TEXT,
    "last_seen_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "push_devices_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "profiles" (
    "user_id" UUID NOT NULL,
    "handle" TEXT NOT NULL,
    "display_name" TEXT,
    "bio" TEXT,
    "avatar_upload_id" UUID,
    "banner_upload_id" UUID,
    "city" TEXT,
    "city_visible" BOOLEAN NOT NULL DEFAULT false,
    "country_code" CHAR(2),
    "locale" TEXT NOT NULL DEFAULT 'fr',
    "is_private" BOOLEAN NOT NULL DEFAULT false,
    "hide_like_counts" BOOLEAN NOT NULL DEFAULT false,
    "calm_mode" BOOLEAN NOT NULL DEFAULT false,
    "influence_public" BOOLEAN NOT NULL DEFAULT false,
    "quiet_start_min" SMALLINT NOT NULL DEFAULT 1320,
    "quiet_end_min" SMALLINT NOT NULL DEFAULT 480,
    "pinned_title" TEXT,
    "signature_garment_id" UUID,
    "xp_total" INTEGER NOT NULL DEFAULT 0,
    "level" SMALLINT NOT NULL DEFAULT 1,
    "influence_score" SMALLINT NOT NULL DEFAULT 0,
    "creation_days" INTEGER NOT NULL DEFAULT 0,
    "return_bonus_xp" INTEGER NOT NULL DEFAULT 0,
    "followers_count" INTEGER NOT NULL DEFAULT 0,
    "following_count" INTEGER NOT NULL DEFAULT 0,
    "outfits_count" INTEGER NOT NULL DEFAULT 0,
    "mutations_count" INTEGER NOT NULL DEFAULT 0,
    "inspired_count" INTEGER NOT NULL DEFAULT 0,
    "style_dna" JSONB,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "profiles_pkey" PRIMARY KEY ("user_id")
);

-- CreateTable
CREATE TABLE "uploads" (
    "id" UUID NOT NULL,
    "owner_id" UUID,
    "kind" "upload_kind" NOT NULL,
    "status" "upload_status" NOT NULL DEFAULT 'PENDING',
    "storage_key" TEXT NOT NULL,
    "mime_type" TEXT NOT NULL,
    "bytes" INTEGER,
    "width" INTEGER,
    "height" INTEGER,
    "sha256" TEXT,
    "moderation" JSONB,
    "rejected_reason" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ready_at" TIMESTAMPTZ(3),

    CONSTRAINT "uploads_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "categories" (
    "id" SMALLSERIAL NOT NULL,
    "slug" TEXT NOT NULL,
    "name_fr" TEXT NOT NULL,
    "name_en" TEXT NOT NULL,
    "family" "garment_family" NOT NULL,
    "sort_order" SMALLINT NOT NULL DEFAULT 0,

    CONSTRAINT "categories_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "brands" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "brands_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "style_tags" (
    "id" SMALLSERIAL NOT NULL,
    "slug" TEXT NOT NULL,
    "name_fr" TEXT NOT NULL,
    "name_en" TEXT NOT NULL,
    "sort_order" SMALLINT NOT NULL DEFAULT 0,

    CONSTRAINT "style_tags_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "garments" (
    "id" UUID NOT NULL,
    "source" "garment_source" NOT NULL,
    "owner_id" UUID,
    "category_id" SMALLINT NOT NULL,
    "brand_id" UUID,
    "name" TEXT NOT NULL,
    "model_ref" TEXT,
    "color_primary" TEXT NOT NULL,
    "colors" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "fit" TEXT,
    "season_tag" TEXT,
    "price_ref_cents" INTEGER,
    "price_currency" CHAR(3),
    "price_ref_at" TIMESTAMPTZ(3),
    "image_upload_id" UUID,
    "license_source" "license_source" NOT NULL,
    "license_ref" TEXT,
    "status" "garment_status" NOT NULL DEFAULT 'ACTIVE',
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "uses_count" INTEGER NOT NULL DEFAULT 0,
    "inherited_count" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "garments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "garment_style_tags" (
    "garment_id" UUID NOT NULL,
    "style_tag_id" SMALLINT NOT NULL,

    CONSTRAINT "garment_style_tags_pkey" PRIMARY KEY ("garment_id","style_tag_id")
);

-- CreateTable
CREATE TABLE "wardrobe_items" (
    "user_id" UUID NOT NULL,
    "garment_id" UUID NOT NULL,
    "owned" BOOLEAN NOT NULL DEFAULT true,
    "note" TEXT,
    "added_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "wardrobe_items_pkey" PRIMARY KEY ("user_id","garment_id")
);

-- CreateTable
CREATE TABLE "profile_style_tags" (
    "user_id" UUID NOT NULL,
    "style_tag_id" SMALLINT NOT NULL,
    "rank" SMALLINT NOT NULL DEFAULT 0,

    CONSTRAINT "profile_style_tags_pkey" PRIMARY KEY ("user_id","style_tag_id")
);

-- CreateTable
CREATE TABLE "outfit_drafts" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "parent_outfit_id" UUID,
    "payload" JSONB NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "outfit_drafts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "outfits" (
    "id" UUID NOT NULL,
    "author_id" UUID,
    "parent_id" UUID,
    "root_id" UUID NOT NULL DEFAULT '00000000-0000-0000-0000-000000000000'::uuid,
    "generation" INTEGER NOT NULL DEFAULT 0,
    "path" UUID[] DEFAULT ARRAY[]::UUID[],
    "eff_generation" INTEGER NOT NULL DEFAULT 0,
    "status" "outfit_status" NOT NULL DEFAULT 'PUBLISHED',
    "ghost_reason" "ghost_reason",
    "visibility" "outfit_visibility" NOT NULL DEFAULT 'PUBLIC',
    "mutation_policy" "mutation_policy" NOT NULL DEFAULT 'OPEN',
    "origin" "outfit_origin" NOT NULL DEFAULT 'ORGANIC',
    "is_self_mutation" BOOLEAN NOT NULL DEFAULT false,
    "caption" TEXT,
    "render_upload_id" UUID,
    "canvas" JSONB,
    "country_code" CHAR(2),
    "garment_set_hash" TEXT NOT NULL,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "likes_count" INTEGER NOT NULL DEFAULT 0,
    "saves_count" INTEGER NOT NULL DEFAULT 0,
    "critiques_count" INTEGER NOT NULL DEFAULT 0,
    "comments_count" INTEGER NOT NULL DEFAULT 0,
    "children_count" INTEGER NOT NULL DEFAULT 0,
    "descendants_count" INTEGER NOT NULL DEFAULT 0,
    "last_mutated_at" TIMESTAMPTZ(3),
    "published_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,
    "deleted_at" TIMESTAMPTZ(3),
    "created_txid" BIGINT NOT NULL DEFAULT txid_current(),

    CONSTRAINT "outfits_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "outfit_items" (
    "id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "garment_id" UUID NOT NULL,
    "family" "garment_family" NOT NULL DEFAULT 'ACCESSORY',
    "is_main" BOOLEAN NOT NULL DEFAULT false,
    "inherited_from_item_id" UUID,
    "origin_item_id" UUID,
    "survival_generations" SMALLINT NOT NULL DEFAULT 1,
    "pos_x" REAL NOT NULL DEFAULT 0.5,
    "pos_y" REAL NOT NULL DEFAULT 0.5,
    "scale" REAL NOT NULL DEFAULT 1,
    "rotation_deg" REAL NOT NULL DEFAULT 0,
    "z_index" SMALLINT NOT NULL DEFAULT 0,

    CONSTRAINT "outfit_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "outfit_style_tags" (
    "outfit_id" UUID NOT NULL,
    "style_tag_id" SMALLINT NOT NULL,
    "is_primary" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "outfit_style_tags_pkey" PRIMARY KEY ("outfit_id","style_tag_id")
);

-- CreateTable
CREATE TABLE "lineages" (
    "root_outfit_id" UUID NOT NULL,
    "code" TEXT NOT NULL,
    "node_count" INTEGER NOT NULL DEFAULT 1,
    "max_generation" INTEGER NOT NULL DEFAULT 0,
    "stylist_count" INTEGER NOT NULL DEFAULT 1,
    "country_count" INTEGER NOT NULL DEFAULT 0,
    "leaf_count" INTEGER NOT NULL DEFAULT 1,
    "top_survivor_item_id" UUID,
    "top_survivor_gens" SMALLINT NOT NULL DEFAULT 1,
    "mutations_24h" INTEGER NOT NULL DEFAULT 0,
    "last_mutation_at" TIMESTAMPTZ(3),
    "stats_computed_at" TIMESTAMPTZ(3),
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "lineages_pkey" PRIMARY KEY ("root_outfit_id")
);

-- CreateTable
CREATE TABLE "heritage_thanks" (
    "outfit_id" UUID NOT NULL,
    "from_user_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "heritage_thanks_pkey" PRIMARY KEY ("outfit_id","from_user_id")
);

-- CreateTable
CREATE TABLE "follows" (
    "follower_id" UUID NOT NULL,
    "followee_id" UUID NOT NULL,
    "status" "follow_status" NOT NULL DEFAULT 'ACCEPTED',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "follows_pkey" PRIMARY KEY ("follower_id","followee_id")
);

-- CreateTable
CREATE TABLE "likes" (
    "user_id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "likes_pkey" PRIMARY KEY ("user_id","outfit_id")
);

-- CreateTable
CREATE TABLE "saves" (
    "user_id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "saves_pkey" PRIMARY KEY ("user_id","outfit_id")
);

-- CreateTable
CREATE TABLE "critiques" (
    "id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "author_id" UUID,
    "tags" "critique_tag"[],
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "critiques_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "comments" (
    "id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "author_id" UUID,
    "parent_id" UUID,
    "body" TEXT NOT NULL,
    "status" "comment_status" NOT NULL DEFAULT 'VISIBLE',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "edited_at" TIMESTAMPTZ(3),
    "deleted_at" TIMESTAMPTZ(3),

    CONSTRAINT "comments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "collections" (
    "id" UUID NOT NULL,
    "owner_id" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "visibility" "collection_visibility" NOT NULL DEFAULT 'PRIVATE',
    "cover_upload_id" UUID,
    "items_count" INTEGER NOT NULL DEFAULT 0,
    "saves_count" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "collections_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "collection_items" (
    "collection_id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "position" INTEGER NOT NULL DEFAULT 0,
    "added_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "collection_items_pkey" PRIMARY KEY ("collection_id","outfit_id")
);

-- CreateTable
CREATE TABLE "blocks" (
    "blocker_id" UUID NOT NULL,
    "blocked_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "blocks_pkey" PRIMARY KEY ("blocker_id","blocked_id")
);

-- CreateTable
CREATE TABLE "reports" (
    "id" UUID NOT NULL,
    "reporter_id" UUID,
    "target_type" "report_target_type" NOT NULL,
    "target_id" UUID NOT NULL,
    "reason" "report_reason" NOT NULL,
    "details" TEXT,
    "snapshot" JSONB,
    "status" "report_status" NOT NULL DEFAULT 'OPEN',
    "handler_id" UUID,
    "resolution" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "resolved_at" TIMESTAMPTZ(3),

    CONSTRAINT "reports_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notifications" (
    "id" UUID NOT NULL,
    "recipient_id" UUID NOT NULL,
    "type" "notification_type" NOT NULL,
    "actor_id" UUID,
    "outfit_id" UUID,
    "group_key" TEXT,
    "group_count" INTEGER NOT NULL DEFAULT 1,
    "payload" JSONB,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "read_at" TIMESTAMPTZ(3),
    "pushed_at" TIMESTAMPTZ(3),

    CONSTRAINT "notifications_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notification_preferences" (
    "user_id" UUID NOT NULL,
    "type" "notification_type" NOT NULL,
    "push" BOOLEAN NOT NULL DEFAULT true,
    "in_app" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "notification_preferences_pkey" PRIMARY KEY ("user_id","type")
);

-- CreateTable
CREATE TABLE "challenges" (
    "id" UUID NOT NULL,
    "kind" "challenge_kind" NOT NULL DEFAULT 'DAILY_DROP',
    "market" VARCHAR(8) NOT NULL,
    "timezone" TEXT NOT NULL,
    "drop_date" DATE NOT NULL,
    "title" TEXT NOT NULL,
    "root_outfit_id" UUID NOT NULL,
    "imposed_item_id" UUID NOT NULL,
    "sponsor_name" TEXT,
    "starts_at" TIMESTAMPTZ(3) NOT NULL,
    "ends_at" TIMESTAMPTZ(3) NOT NULL,
    "status" "challenge_status" NOT NULL DEFAULT 'SCHEDULED',
    "season_id" UUID,
    "participants_count" INTEGER NOT NULL DEFAULT 0,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "challenges_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "challenge_entries" (
    "challenge_id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "percentile" REAL,

    CONSTRAINT "challenge_entries_pkey" PRIMARY KEY ("challenge_id","user_id")
);

-- CreateTable
CREATE TABLE "seasons" (
    "id" UUID NOT NULL,
    "number" SMALLINT NOT NULL,
    "name" TEXT NOT NULL,
    "theme" TEXT,
    "starts_at" TIMESTAMPTZ(3) NOT NULL,
    "ends_at" TIMESTAMPTZ(3) NOT NULL,
    "offseason_ends_at" TIMESTAMPTZ(3) NOT NULL,
    "grand_tree_root_id" UUID,
    "constants" JSONB,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "seasons_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "battles" (
    "id" UUID NOT NULL,
    "kind" "battle_kind" NOT NULL,
    "seed_type" "battle_seed_type" NOT NULL,
    "seed_outfit_id" UUID,
    "seed_garment_ids" UUID[] DEFAULT ARRAY[]::UUID[],
    "chaos_rng_seed" TEXT,
    "challenge_id" UUID,
    "season_id" UUID,
    "created_by_id" UUID,
    "opponent_id" UUID,
    "status" "battle_status" NOT NULL DEFAULT 'DRAFT',
    "submission_ends_at" TIMESTAMPTZ(3) NOT NULL,
    "voting_ends_at" TIMESTAMPTZ(3) NOT NULL,
    "revealed_at" TIMESTAMPTZ(3),
    "entries_count" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "battles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "battle_entries" (
    "id" UUID NOT NULL,
    "battle_id" UUID NOT NULL,
    "outfit_id" UUID NOT NULL,
    "user_id" UUID,
    "bt_strength" DOUBLE PRECISION,
    "weighted_duels" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "rank" INTEGER,
    "percentile" REAL,
    "disqualified_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "battle_entries_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "votes" (
    "id" UUID NOT NULL,
    "battle_id" UUID NOT NULL,
    "voter_id" UUID,
    "entry_a_id" UUID NOT NULL,
    "entry_b_id" UUID NOT NULL,
    "outcome" "vote_outcome" NOT NULL,
    "is_control" BOOLEAN NOT NULL DEFAULT false,
    "decision_ms" INTEGER,
    "weight" REAL NOT NULL DEFAULT 1,
    "weight_final" REAL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "votes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "player_ratings" (
    "season_id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "rating" DOUBLE PRECISION NOT NULL DEFAULT 1500,
    "rd" DOUBLE PRECISION NOT NULL DEFAULT 350,
    "volatility" DOUBLE PRECISION NOT NULL DEFAULT 0.06,
    "contests" INTEGER NOT NULL DEFAULT 0,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "player_ratings_pkey" PRIMARY KEY ("season_id","user_id")
);

-- CreateTable
CREATE TABLE "rankings" (
    "id" UUID NOT NULL,
    "board" "ranking_board" NOT NULL,
    "season_id" UUID,
    "period_start" DATE NOT NULL,
    "user_id" UUID NOT NULL,
    "rank" INTEGER NOT NULL,
    "score" DOUBLE PRECISION NOT NULL,
    "division" TEXT,
    "computed_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "rankings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "xp_events" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "action" TEXT NOT NULL,
    "ref_id" UUID,
    "amount" SMALLINT NOT NULL,
    "raw_amount" SMALLINT NOT NULL,
    "day" DATE NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "xp_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "mission_definitions" (
    "id" UUID NOT NULL,
    "code" TEXT NOT NULL,
    "period" "mission_period" NOT NULL,
    "title_fr" TEXT NOT NULL,
    "title_en" TEXT NOT NULL,
    "xp_reward" SMALLINT NOT NULL,
    "criteria" JSONB NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "mission_definitions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_missions" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "mission_id" UUID NOT NULL,
    "assigned_for" DATE NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "progress" INTEGER NOT NULL DEFAULT 0,
    "target" INTEGER NOT NULL DEFAULT 1,
    "completed_at" TIMESTAMPTZ(3),
    "rerolled" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "user_missions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "achievements" (
    "id" UUID NOT NULL,
    "code" TEXT NOT NULL,
    "name_fr" TEXT NOT NULL,
    "name_en" TEXT NOT NULL,
    "description_fr" TEXT NOT NULL,
    "description_en" TEXT NOT NULL,
    "criteria" JSONB NOT NULL,
    "is_seasonal" BOOLEAN NOT NULL DEFAULT false,
    "sort_order" SMALLINT NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "achievements_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_achievements" (
    "user_id" UUID NOT NULL,
    "achievement_id" UUID NOT NULL,
    "unlocked_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "context" JSONB,

    CONSTRAINT "user_achievements_pkey" PRIMARY KEY ("user_id","achievement_id")
);

-- CreateTable
CREATE TABLE "influence_snapshots" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "computed_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "formula_version" TEXT NOT NULL,
    "score" SMALLINT NOT NULL,
    "inspired" DOUBLE PRECISION NOT NULL,
    "mutations" DOUBLE PRECISION NOT NULL,
    "depth" DOUBLE PRECISION NOT NULL,
    "competition" DOUBLE PRECISION NOT NULL,
    "originality" DOUBLE PRECISION NOT NULL,
    "diversity" DOUBLE PRECISION NOT NULL,
    "components" JSONB,

    CONSTRAINT "influence_snapshots_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "outfit_features" (
    "outfit_id" UUID NOT NULL,
    "style" vector(13) NOT NULL,
    "dominant" SMALLINT NOT NULL,
    "palette" JSONB,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "outfit_features_pkey" PRIMARY KEY ("outfit_id")
);

-- CreateTable
CREATE TABLE "user_taste" (
    "user_id" UUID NOT NULL,
    "vec" vector(13) NOT NULL,
    "mass" REAL NOT NULL DEFAULT 0,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "user_taste_pkey" PRIMARY KEY ("user_id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE INDEX "users_status_deletion_scheduled_for_idx" ON "users"("status", "deletion_scheduled_for");

-- CreateIndex
CREATE INDEX "users_is_demo_idx" ON "users"("is_demo");

-- CreateIndex
CREATE INDEX "auth_identities_user_id_idx" ON "auth_identities"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "auth_identities_provider_provider_user_id_key" ON "auth_identities"("provider", "provider_user_id");

-- CreateIndex
CREATE UNIQUE INDEX "sessions_token_hash_key" ON "sessions"("token_hash");

-- CreateIndex
CREATE UNIQUE INDEX "sessions_replaced_by_id_key" ON "sessions"("replaced_by_id");

-- CreateIndex
CREATE INDEX "sessions_user_id_idx" ON "sessions"("user_id");

-- CreateIndex
CREATE INDEX "sessions_family_id_idx" ON "sessions"("family_id");

-- CreateIndex
CREATE INDEX "sessions_expires_at_idx" ON "sessions"("expires_at");

-- CreateIndex
CREATE UNIQUE INDEX "push_devices_push_token_key" ON "push_devices"("push_token");

-- CreateIndex
CREATE INDEX "push_devices_user_id_idx" ON "push_devices"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "profiles_handle_key" ON "profiles"("handle");

-- CreateIndex
CREATE UNIQUE INDEX "uploads_storage_key_key" ON "uploads"("storage_key");

-- CreateIndex
CREATE INDEX "uploads_owner_id_kind_idx" ON "uploads"("owner_id", "kind");

-- CreateIndex
CREATE INDEX "uploads_status_created_at_idx" ON "uploads"("status", "created_at");

-- CreateIndex
CREATE INDEX "uploads_sha256_idx" ON "uploads"("sha256");

-- CreateIndex
CREATE UNIQUE INDEX "categories_slug_key" ON "categories"("slug");

-- CreateIndex
CREATE INDEX "categories_family_idx" ON "categories"("family");

-- CreateIndex
CREATE UNIQUE INDEX "brands_slug_key" ON "brands"("slug");

-- CreateIndex
CREATE UNIQUE INDEX "style_tags_slug_key" ON "style_tags"("slug");

-- CreateIndex
CREATE INDEX "garments_category_id_status_color_primary_idx" ON "garments"("category_id", "status", "color_primary");

-- CreateIndex
CREATE INDEX "garments_source_owner_id_idx" ON "garments"("source", "owner_id");

-- CreateIndex
CREATE INDEX "garments_brand_id_idx" ON "garments"("brand_id");

-- CreateIndex
CREATE INDEX "garments_status_uses_count_idx" ON "garments"("status", "uses_count" DESC);

-- CreateIndex
CREATE INDEX "garments_created_at_idx" ON "garments"("created_at" DESC);

-- CreateIndex
CREATE INDEX "garments_colors_gin" ON "garments" USING GIN ("colors");

-- CreateIndex
CREATE INDEX "garment_style_tags_style_tag_id_idx" ON "garment_style_tags"("style_tag_id");

-- CreateIndex
CREATE INDEX "wardrobe_items_garment_id_idx" ON "wardrobe_items"("garment_id");

-- CreateIndex
CREATE INDEX "outfit_drafts_user_id_updated_at_idx" ON "outfit_drafts"("user_id", "updated_at" DESC);

-- CreateIndex
CREATE INDEX "outfits_parent_id_published_at_idx" ON "outfits"("parent_id", "published_at" DESC);

-- CreateIndex
CREATE INDEX "outfits_root_id_generation_idx" ON "outfits"("root_id", "generation");

-- CreateIndex
CREATE INDEX "outfits_author_id_published_at_idx" ON "outfits"("author_id", "published_at" DESC);

-- CreateIndex
CREATE INDEX "outfits_published_at_idx" ON "outfits"("published_at" DESC);

-- CreateIndex
CREATE INDEX "outfits_author_id_garment_set_hash_idx" ON "outfits"("author_id", "garment_set_hash");

-- CreateIndex
CREATE INDEX "outfit_items_garment_id_idx" ON "outfit_items"("garment_id");

-- CreateIndex
CREATE INDEX "outfit_items_inherited_from_item_id_idx" ON "outfit_items"("inherited_from_item_id");

-- CreateIndex
CREATE INDEX "outfit_items_origin_item_id_survival_generations_idx" ON "outfit_items"("origin_item_id", "survival_generations" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "outfit_items_outfit_id_garment_id_key" ON "outfit_items"("outfit_id", "garment_id");

-- CreateIndex
CREATE INDEX "outfit_style_tags_style_tag_id_idx" ON "outfit_style_tags"("style_tag_id");

-- CreateIndex
CREATE UNIQUE INDEX "lineages_code_key" ON "lineages"("code");

-- CreateIndex
CREATE INDEX "lineages_mutations_24h_idx" ON "lineages"("mutations_24h" DESC);

-- CreateIndex
CREATE INDEX "lineages_node_count_idx" ON "lineages"("node_count" DESC);

-- CreateIndex
CREATE INDEX "follows_followee_id_status_created_at_idx" ON "follows"("followee_id", "status", "created_at" DESC);

-- CreateIndex
CREATE INDEX "likes_outfit_id_created_at_idx" ON "likes"("outfit_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "saves_user_id_created_at_idx" ON "saves"("user_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "saves_outfit_id_idx" ON "saves"("outfit_id");

-- CreateIndex
CREATE INDEX "critiques_author_id_idx" ON "critiques"("author_id");

-- CreateIndex
CREATE UNIQUE INDEX "critiques_outfit_id_author_id_key" ON "critiques"("outfit_id", "author_id");

-- CreateIndex
CREATE INDEX "comments_outfit_id_created_at_idx" ON "comments"("outfit_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "comments_author_id_idx" ON "comments"("author_id");

-- CreateIndex
CREATE INDEX "comments_parent_id_idx" ON "comments"("parent_id");

-- CreateIndex
CREATE INDEX "collections_owner_id_updated_at_idx" ON "collections"("owner_id", "updated_at" DESC);

-- CreateIndex
CREATE INDEX "collection_items_outfit_id_idx" ON "collection_items"("outfit_id");

-- CreateIndex
CREATE INDEX "blocks_blocked_id_idx" ON "blocks"("blocked_id");

-- CreateIndex
CREATE INDEX "reports_status_created_at_idx" ON "reports"("status", "created_at");

-- CreateIndex
CREATE INDEX "reports_target_type_target_id_idx" ON "reports"("target_type", "target_id");

-- CreateIndex
CREATE INDEX "reports_reporter_id_idx" ON "reports"("reporter_id");

-- CreateIndex
CREATE INDEX "notifications_recipient_id_created_at_idx" ON "notifications"("recipient_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "notifications_recipient_id_group_key_idx" ON "notifications"("recipient_id", "group_key");

-- CreateIndex
CREATE INDEX "notifications_created_at_idx" ON "notifications"("created_at");

-- CreateIndex
CREATE UNIQUE INDEX "challenges_root_outfit_id_key" ON "challenges"("root_outfit_id");

-- CreateIndex
CREATE INDEX "challenges_status_starts_at_idx" ON "challenges"("status", "starts_at");

-- CreateIndex
CREATE UNIQUE INDEX "challenges_kind_market_drop_date_key" ON "challenges"("kind", "market", "drop_date");

-- CreateIndex
CREATE UNIQUE INDEX "challenge_entries_outfit_id_key" ON "challenge_entries"("outfit_id");

-- CreateIndex
CREATE UNIQUE INDEX "seasons_number_key" ON "seasons"("number");

-- CreateIndex
CREATE INDEX "seasons_starts_at_idx" ON "seasons"("starts_at");

-- CreateIndex
CREATE INDEX "battles_status_voting_ends_at_idx" ON "battles"("status", "voting_ends_at");

-- CreateIndex
CREATE INDEX "battles_season_id_idx" ON "battles"("season_id");

-- CreateIndex
CREATE INDEX "battle_entries_battle_id_bt_strength_idx" ON "battle_entries"("battle_id", "bt_strength" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "battle_entries_battle_id_outfit_id_key" ON "battle_entries"("battle_id", "outfit_id");

-- CreateIndex
CREATE UNIQUE INDEX "battle_entries_battle_id_user_id_key" ON "battle_entries"("battle_id", "user_id");

-- CreateIndex
CREATE INDEX "votes_battle_id_created_at_idx" ON "votes"("battle_id", "created_at");

-- CreateIndex
CREATE INDEX "votes_entry_a_id_idx" ON "votes"("entry_a_id");

-- CreateIndex
CREATE INDEX "votes_entry_b_id_idx" ON "votes"("entry_b_id");

-- CreateIndex
CREATE UNIQUE INDEX "votes_voter_id_entry_a_id_entry_b_id_is_control_key" ON "votes"("voter_id", "entry_a_id", "entry_b_id", "is_control");

-- CreateIndex
CREATE INDEX "rankings_board_period_start_rank_idx" ON "rankings"("board", "period_start", "rank");

-- CreateIndex
CREATE UNIQUE INDEX "rankings_board_period_start_user_id_key" ON "rankings"("board", "period_start", "user_id");

-- CreateIndex
CREATE INDEX "xp_events_user_id_day_idx" ON "xp_events"("user_id", "day");

-- CreateIndex
CREATE UNIQUE INDEX "xp_events_user_id_action_ref_id_key" ON "xp_events"("user_id", "action", "ref_id");

-- CreateIndex
CREATE UNIQUE INDEX "mission_definitions_code_key" ON "mission_definitions"("code");

-- CreateIndex
CREATE INDEX "user_missions_user_id_expires_at_idx" ON "user_missions"("user_id", "expires_at");

-- CreateIndex
CREATE UNIQUE INDEX "user_missions_user_id_mission_id_assigned_for_key" ON "user_missions"("user_id", "mission_id", "assigned_for");

-- CreateIndex
CREATE UNIQUE INDEX "achievements_code_key" ON "achievements"("code");

-- CreateIndex
CREATE INDEX "user_achievements_achievement_id_idx" ON "user_achievements"("achievement_id");

-- CreateIndex
CREATE INDEX "influence_snapshots_user_id_computed_at_idx" ON "influence_snapshots"("user_id", "computed_at" DESC);

-- CreateIndex
CREATE INDEX "outfit_features_dominant_idx" ON "outfit_features"("dominant");

-- AddForeignKey
ALTER TABLE "auth_identities" ADD CONSTRAINT "auth_identities_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_replaced_by_id_fkey" FOREIGN KEY ("replaced_by_id") REFERENCES "sessions"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "push_devices" ADD CONSTRAINT "push_devices_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profiles" ADD CONSTRAINT "profiles_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profiles" ADD CONSTRAINT "profiles_avatar_upload_id_fkey" FOREIGN KEY ("avatar_upload_id") REFERENCES "uploads"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profiles" ADD CONSTRAINT "profiles_banner_upload_id_fkey" FOREIGN KEY ("banner_upload_id") REFERENCES "uploads"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profiles" ADD CONSTRAINT "profiles_signature_garment_id_fkey" FOREIGN KEY ("signature_garment_id") REFERENCES "garments"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "uploads" ADD CONSTRAINT "uploads_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garments" ADD CONSTRAINT "garments_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garments" ADD CONSTRAINT "garments_category_id_fkey" FOREIGN KEY ("category_id") REFERENCES "categories"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garments" ADD CONSTRAINT "garments_brand_id_fkey" FOREIGN KEY ("brand_id") REFERENCES "brands"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garments" ADD CONSTRAINT "garments_image_upload_id_fkey" FOREIGN KEY ("image_upload_id") REFERENCES "uploads"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garment_style_tags" ADD CONSTRAINT "garment_style_tags_garment_id_fkey" FOREIGN KEY ("garment_id") REFERENCES "garments"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "garment_style_tags" ADD CONSTRAINT "garment_style_tags_style_tag_id_fkey" FOREIGN KEY ("style_tag_id") REFERENCES "style_tags"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "wardrobe_items" ADD CONSTRAINT "wardrobe_items_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "wardrobe_items" ADD CONSTRAINT "wardrobe_items_garment_id_fkey" FOREIGN KEY ("garment_id") REFERENCES "garments"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profile_style_tags" ADD CONSTRAINT "profile_style_tags_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "profiles"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "profile_style_tags" ADD CONSTRAINT "profile_style_tags_style_tag_id_fkey" FOREIGN KEY ("style_tag_id") REFERENCES "style_tags"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_drafts" ADD CONSTRAINT "outfit_drafts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_drafts" ADD CONSTRAINT "outfit_drafts_parent_outfit_id_fkey" FOREIGN KEY ("parent_outfit_id") REFERENCES "outfits"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfits" ADD CONSTRAINT "outfits_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfits" ADD CONSTRAINT "outfits_parent_id_fkey" FOREIGN KEY ("parent_id") REFERENCES "outfits"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfits" ADD CONSTRAINT "outfits_root_id_fkey" FOREIGN KEY ("root_id") REFERENCES "outfits"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfits" ADD CONSTRAINT "outfits_render_upload_id_fkey" FOREIGN KEY ("render_upload_id") REFERENCES "uploads"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_items" ADD CONSTRAINT "outfit_items_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_items" ADD CONSTRAINT "outfit_items_garment_id_fkey" FOREIGN KEY ("garment_id") REFERENCES "garments"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_items" ADD CONSTRAINT "outfit_items_inherited_from_item_id_fkey" FOREIGN KEY ("inherited_from_item_id") REFERENCES "outfit_items"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_items" ADD CONSTRAINT "outfit_items_origin_item_id_fkey" FOREIGN KEY ("origin_item_id") REFERENCES "outfit_items"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_style_tags" ADD CONSTRAINT "outfit_style_tags_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_style_tags" ADD CONSTRAINT "outfit_style_tags_style_tag_id_fkey" FOREIGN KEY ("style_tag_id") REFERENCES "style_tags"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "lineages" ADD CONSTRAINT "lineages_root_outfit_id_fkey" FOREIGN KEY ("root_outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "heritage_thanks" ADD CONSTRAINT "heritage_thanks_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "heritage_thanks" ADD CONSTRAINT "heritage_thanks_from_user_id_fkey" FOREIGN KEY ("from_user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "follows" ADD CONSTRAINT "follows_follower_id_fkey" FOREIGN KEY ("follower_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "follows" ADD CONSTRAINT "follows_followee_id_fkey" FOREIGN KEY ("followee_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "likes" ADD CONSTRAINT "likes_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "likes" ADD CONSTRAINT "likes_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saves" ADD CONSTRAINT "saves_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saves" ADD CONSTRAINT "saves_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "critiques" ADD CONSTRAINT "critiques_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "critiques" ADD CONSTRAINT "critiques_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "comments" ADD CONSTRAINT "comments_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "comments" ADD CONSTRAINT "comments_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "comments" ADD CONSTRAINT "comments_parent_id_fkey" FOREIGN KEY ("parent_id") REFERENCES "comments"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "collections" ADD CONSTRAINT "collections_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "collections" ADD CONSTRAINT "collections_cover_upload_id_fkey" FOREIGN KEY ("cover_upload_id") REFERENCES "uploads"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "collection_items" ADD CONSTRAINT "collection_items_collection_id_fkey" FOREIGN KEY ("collection_id") REFERENCES "collections"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "collection_items" ADD CONSTRAINT "collection_items_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "blocks" ADD CONSTRAINT "blocks_blocker_id_fkey" FOREIGN KEY ("blocker_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "blocks" ADD CONSTRAINT "blocks_blocked_id_fkey" FOREIGN KEY ("blocked_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reports" ADD CONSTRAINT "reports_reporter_id_fkey" FOREIGN KEY ("reporter_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reports" ADD CONSTRAINT "reports_handler_id_fkey" FOREIGN KEY ("handler_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_recipient_id_fkey" FOREIGN KEY ("recipient_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_actor_id_fkey" FOREIGN KEY ("actor_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notification_preferences" ADD CONSTRAINT "notification_preferences_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenges" ADD CONSTRAINT "challenges_root_outfit_id_fkey" FOREIGN KEY ("root_outfit_id") REFERENCES "outfits"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenges" ADD CONSTRAINT "challenges_imposed_item_id_fkey" FOREIGN KEY ("imposed_item_id") REFERENCES "outfit_items"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenges" ADD CONSTRAINT "challenges_season_id_fkey" FOREIGN KEY ("season_id") REFERENCES "seasons"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenge_entries" ADD CONSTRAINT "challenge_entries_challenge_id_fkey" FOREIGN KEY ("challenge_id") REFERENCES "challenges"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenge_entries" ADD CONSTRAINT "challenge_entries_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "challenge_entries" ADD CONSTRAINT "challenge_entries_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battles" ADD CONSTRAINT "battles_seed_outfit_id_fkey" FOREIGN KEY ("seed_outfit_id") REFERENCES "outfits"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battles" ADD CONSTRAINT "battles_challenge_id_fkey" FOREIGN KEY ("challenge_id") REFERENCES "challenges"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battles" ADD CONSTRAINT "battles_season_id_fkey" FOREIGN KEY ("season_id") REFERENCES "seasons"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battles" ADD CONSTRAINT "battles_created_by_id_fkey" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battles" ADD CONSTRAINT "battles_opponent_id_fkey" FOREIGN KEY ("opponent_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battle_entries" ADD CONSTRAINT "battle_entries_battle_id_fkey" FOREIGN KEY ("battle_id") REFERENCES "battles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battle_entries" ADD CONSTRAINT "battle_entries_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "battle_entries" ADD CONSTRAINT "battle_entries_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "votes" ADD CONSTRAINT "votes_battle_id_fkey" FOREIGN KEY ("battle_id") REFERENCES "battles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "votes" ADD CONSTRAINT "votes_voter_id_fkey" FOREIGN KEY ("voter_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "votes" ADD CONSTRAINT "votes_entry_a_id_fkey" FOREIGN KEY ("entry_a_id") REFERENCES "battle_entries"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "votes" ADD CONSTRAINT "votes_entry_b_id_fkey" FOREIGN KEY ("entry_b_id") REFERENCES "battle_entries"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "player_ratings" ADD CONSTRAINT "player_ratings_season_id_fkey" FOREIGN KEY ("season_id") REFERENCES "seasons"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "player_ratings" ADD CONSTRAINT "player_ratings_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "rankings" ADD CONSTRAINT "rankings_season_id_fkey" FOREIGN KEY ("season_id") REFERENCES "seasons"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "rankings" ADD CONSTRAINT "rankings_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "xp_events" ADD CONSTRAINT "xp_events_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_missions" ADD CONSTRAINT "user_missions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_missions" ADD CONSTRAINT "user_missions_mission_id_fkey" FOREIGN KEY ("mission_id") REFERENCES "mission_definitions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_achievements" ADD CONSTRAINT "user_achievements_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_achievements" ADD CONSTRAINT "user_achievements_achievement_id_fkey" FOREIGN KEY ("achievement_id") REFERENCES "achievements"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "influence_snapshots" ADD CONSTRAINT "influence_snapshots_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "outfit_features" ADD CONSTRAINT "outfit_features_outfit_id_fkey" FOREIGN KEY ("outfit_id") REFERENCES "outfits"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_taste" ADD CONSTRAINT "user_taste_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- ==== integrity.sql (agent 09), collé tel quel ====
-- =============================================================================
-- MUTATION — intégrité SQL complémentaire au schéma Prisma
-- Agent 09 · 18/12/2026 · PostgreSQL ≥ 16
--
-- USAGE : `prisma migrate dev --create-only --name init`, puis COLLER ce fichier à la
-- fin de migrations/<ts>_init/migration.sql, puis `prisma migrate dev`.
-- Tout ce qui est ici est INVISIBLE pour Prisma (CHECK, triggers, fonctions, index
-- partiels/GIN) : Prisma ne le supprime pas lors des migrations suivantes (vérifié
-- par `prisma migrate diff`, cf. DATABASE.md §12), mais il ne le connaît pas non plus.
-- Toute migration qui touche ces tables doit relire ce fichier.
--
-- Codes d'erreur (SQLSTATE personnalisés, classe « MU ») — mappés par l'API vers des
-- messages utilisateur (cf. DATABASE.md §4.4) :
--   MU001 parent non mutable (fantôme, masqué, mutation fermée)
--   MU002 blocage entre l'auteur et le créateur du parent
--   MU003 mutation réservée aux abonnés
--   MU004 chronologie : enfant publié avant son parent
--   MU010 3 à 6 pièces principales           MU011 0 à 4 secondaires
--   MU012 il faut ≥ 1 haut (ou couche ext.), ≥ 1 bas, ≥ 1 chaussure
--   MU020 une racine (G0) ne peut pas avoir de pièce héritée
--   MU021 une mutation doit avoir exactement 1 pièce héritée
--   MU022 la pièce héritée doit être une pièce PRINCIPALE du PARENT
--   MU023 pièce héritée ≠ vêtement de la pièce source
--   MU024 la tenue réutilise une autre pièce principale du parent
--   MU030 composition immuable après publication
--   MU031 champs d'arbre immuables (parent, racine, génération, chemin)
--   MU040 participation Daily Drop invalide
--   MU041 pièce imposée invalide (hors racine ou secondaire)
--   MU099 garde-fou anti-cycle déclenché (ne devrait jamais arriver)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. CONTRAINTES CHECK
-- -----------------------------------------------------------------------------

ALTER TABLE users
  ADD CONSTRAINT users_email_normalized_chk CHECK (email IS NULL OR (email = lower(email) AND email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')),
  ADD CONSTRAINT users_deletion_chk CHECK ((status = 'PENDING_DELETION') = (deletion_scheduled_for IS NOT NULL));

ALTER TABLE profiles
  ADD CONSTRAINT profiles_handle_chk     CHECK (handle ~ '^[a-z0-9._]{3,24}$' AND handle !~ '^\.|\.$|\.\.'),
  ADD CONSTRAINT profiles_country_chk    CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  ADD CONSTRAINT profiles_quiet_chk      CHECK (quiet_start_min BETWEEN 0 AND 1439 AND quiet_end_min BETWEEN 0 AND 1439),
  ADD CONSTRAINT profiles_level_chk      CHECK (level BETWEEN 1 AND 50),
  ADD CONSTRAINT profiles_influence_chk  CHECK (influence_score BETWEEN 0 AND 1000),
  ADD CONSTRAINT profiles_counters_chk   CHECK (xp_total >= 0 AND followers_count >= 0 AND following_count >= 0
                                               AND outfits_count >= 0 AND mutations_count >= 0 AND inspired_count >= 0
                                               AND creation_days >= 0 AND return_bonus_xp >= 0);

ALTER TABLE garments
  -- Un upload utilisateur est sous licence CGU ; le catalogue maison n'a pas de propriétaire.
  ADD CONSTRAINT garments_license_chk CHECK (
        (source = 'USER_UPLOAD' AND license_source = 'USER_GRANT')
     OR (source = 'CATALOG' AND license_source <> 'USER_GRANT' AND owner_id IS NULL)),
  ADD CONSTRAINT garments_price_chk CHECK (
        price_ref_cents IS NULL OR (price_ref_cents >= 0 AND price_currency IS NOT NULL AND price_ref_at IS NOT NULL)),
  ADD CONSTRAINT garments_counters_chk CHECK (uses_count >= 0 AND inherited_count >= 0);

ALTER TABLE outfits
  ADD CONSTRAINT outfits_no_self_parent_chk CHECK (parent_id IS NULL OR parent_id <> id),
  ADD CONSTRAINT outfits_root_chk  CHECK ((parent_id IS NULL) = (generation = 0) AND (parent_id IS NULL) = (root_id = id)),
  ADD CONSTRAINT outfits_eff_generation_chk CHECK (eff_generation BETWEEN 0 AND generation),
  -- Chemin matérialisé cohérent : [racine, …, parent, soi]
  ADD CONSTRAINT outfits_path_chk  CHECK (
        path IS NOT NULL
    AND generation BETWEEN 0 AND 9999
    AND cardinality(path) = generation + 1
    AND path[1] = root_id
    AND path[generation + 1] = id
    AND (parent_id IS NULL OR path[generation] = parent_id)),
  -- Nœud fantôme : auteur et contenu personnel effacés.
  ADD CONSTRAINT outfits_ghost_chk CHECK (
        (status = 'GHOST') = (ghost_reason IS NOT NULL)
    AND (status <> 'GHOST' OR (author_id IS NULL AND caption IS NULL AND deleted_at IS NOT NULL))
    AND (author_id IS NOT NULL OR status = 'GHOST')),
  ADD CONSTRAINT outfits_country_chk  CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  ADD CONSTRAINT outfits_counters_chk CHECK (likes_count >= 0 AND saves_count >= 0 AND critiques_count >= 0
                                            AND comments_count >= 0 AND children_count >= 0 AND descendants_count >= 0);

ALTER TABLE outfit_items
  ADD CONSTRAINT outfit_items_main_chk      CHECK (is_main = (family <> 'ACCESSORY')),
  ADD CONSTRAINT outfit_items_inherit_chk   CHECK (inherited_from_item_id IS NULL OR inherited_from_item_id <> id),
  ADD CONSTRAINT outfit_items_survival_chk  CHECK (survival_generations >= 1
                                                   AND (inherited_from_item_id IS NOT NULL) = (survival_generations > 1)),
  ADD CONSTRAINT outfit_items_canvas_chk    CHECK (pos_x BETWEEN -0.5 AND 1.5 AND pos_y BETWEEN -0.5 AND 1.5
                                                   AND scale > 0 AND scale <= 8 AND rotation_deg BETWEEN -360 AND 360);

ALTER TABLE lineages
  ADD CONSTRAINT lineages_code_chk CHECK (code ~ '^MT-[0-9A-HJKMNP-TV-Z]{4,8}$');  -- Crockford base32

ALTER TABLE follows  ADD CONSTRAINT follows_no_self_chk CHECK (follower_id <> followee_id);
ALTER TABLE blocks   ADD CONSTRAINT blocks_no_self_chk  CHECK (blocker_id <> blocked_id);

CREATE FUNCTION mu_array_is_distinct(anyarray) RETURNS boolean
  LANGUAGE sql IMMUTABLE PARALLEL SAFE AS
$$ SELECT cardinality($1) = (SELECT count(DISTINCT x) FROM unnest($1) AS x) $$;

ALTER TABLE critiques
  ADD CONSTRAINT critiques_tags_chk CHECK (cardinality(tags) BETWEEN 1 AND 3 AND mu_array_is_distinct(tags));

ALTER TABLE comments
  ADD CONSTRAINT comments_body_chk CHECK (char_length(body) BETWEEN 1 AND 500);

ALTER TABLE challenges
  ADD CONSTRAINT challenges_window_chk CHECK (ends_at > starts_at);

ALTER TABLE battles
  ADD CONSTRAINT battles_window_chk CHECK (voting_ends_at > submission_ends_at),
  ADD CONSTRAINT battles_seed_chk CHECK (
        (seed_type = 'OUTFIT'  AND seed_outfit_id IS NOT NULL)
     OR (seed_type = 'GARMENT' AND cardinality(seed_garment_ids) = 1)
     OR (seed_type = 'CHAOS'   AND cardinality(seed_garment_ids) = 3 AND chaos_rng_seed IS NOT NULL)),
  ADD CONSTRAINT battles_duel_chk CHECK ((kind = 'DUEL') = (opponent_id IS NOT NULL)),
  ADD CONSTRAINT battles_dd_chk   CHECK ((kind = 'DAILY_DROP_VOTE') = (challenge_id IS NOT NULL));

ALTER TABLE votes
  ADD CONSTRAINT votes_pair_chk   CHECK (entry_a_id <> entry_b_id),
  ADD CONSTRAINT votes_weight_chk CHECK (weight >= 0 AND (weight_final IS NULL OR weight_final >= 0)
                                         AND (decision_ms IS NULL OR decision_ms >= 0));

ALTER TABLE player_ratings
  ADD CONSTRAINT player_ratings_chk CHECK (rd > 0 AND rd <= 350 AND volatility > 0);

ALTER TABLE xp_events
  ADD CONSTRAINT xp_events_amount_chk CHECK (amount >= 0 AND raw_amount >= 0 AND amount <= 2 * raw_amount);

ALTER TABLE user_missions
  ADD CONSTRAINT user_missions_progress_chk CHECK (progress >= 0 AND target >= 1);

-- -----------------------------------------------------------------------------
-- 2. INDEX PARTIELS / SPÉCIAUX (non exprimables en Prisma)
-- -----------------------------------------------------------------------------

-- D-002 : 1 mutation par utilisateur et par parent (le fantôme libère la place).
CREATE UNIQUE INDEX outfits_one_mutation_per_parent_uq
  ON outfits (parent_id, author_id)
  WHERE parent_id IS NOT NULL AND author_id IS NOT NULL;

-- Au plus UNE pièce héritée par tenue (le « exactement 1 » est vérifié au COMMIT, §4).
CREATE UNIQUE INDEX outfit_items_one_inherited_uq
  ON outfit_items (outfit_id)
  WHERE inherited_from_item_id IS NOT NULL;

-- Sous-arbre : PAS de GIN sur path (abandonné après bench, DATABASE.md §5.2) ; on filtre
-- path[g+1] = X sur l'index (root_id, generation). NB : tout index PLEIN absent de
-- schema.prisma est supprimé par `prisma migrate diff` → les index GIN/BTREE pleins
-- vont dans schema.prisma, seuls les index partiels / HNSW restent ici (DATABASE.md §12).

-- Feed « récents publics » et pagination curseur (published_at, id).
CREATE INDEX outfits_feed_public_idx
  ON outfits (published_at DESC, id DESC)
  WHERE status = 'PUBLISHED' AND visibility = 'PUBLIC';

-- « Sois le premier à muter » : tenues publiées sans enfant, récentes.
CREATE INDEX outfits_unmutated_idx
  ON outfits (published_at DESC)
  WHERE status = 'PUBLISHED' AND children_count = 0;

-- Enfants d'un nœud triés par popularité (vue ADN : branches principales d'abord).
CREATE INDEX outfits_children_rank_idx
  ON outfits (parent_id, descendants_count DESC, id)
  WHERE parent_id IS NOT NULL;

-- Notifications non lues.
CREATE INDEX notifications_unread_idx
  ON notifications (recipient_id, created_at DESC)
  WHERE read_at IS NULL;

-- Signalements à traiter.
CREATE INDEX reports_open_idx ON reports (created_at) WHERE status IN ('OPEN', 'IN_REVIEW');

-- Purge des comptes à supprimer.
CREATE INDEX users_pending_deletion_idx ON users (deletion_scheduled_for) WHERE status = 'PENDING_DELETION';

-- Recherche catalogue (couleur multiple) → garments_colors_gin, déclaré dans schema.prisma.

-- -----------------------------------------------------------------------------
-- 3. ARBRE : calcul des champs à l'insertion + immuabilité
-- -----------------------------------------------------------------------------
--
-- Pourquoi un cycle est IMPOSSIBLE par construction (preuve complète : DATABASE.md §3.3) :
--  (1) parent_id est fixé à l'INSERT et ne peut plus changer (trigger outfits_immutable_bu) ;
--  (2) la FK impose que le parent existe AVANT l'enfant ; une ligne ne peut donc
--      référencer qu'une ligne déjà présente ;
--  (3) generation(enfant) = generation(parent) + 1 (calculé ici, immuable, vérifié par CHECK).
--  Un cycle x0 → x1 → … → xk = x0 donnerait generation(x0) = generation(x0) + k avec k ≥ 1. ∎
--  Garde-fou supplémentaire : on vérifie que NEW.id n'apparaît pas déjà dans parent.path
--  (cas pathologique : réutilisation d'un id), et l'auto-parenté est interdite par CHECK.

CREATE FUNCTION outfits_tree_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  p outfits%ROWTYPE;
BEGIN
  IF NEW.parent_id IS NULL THEN
    NEW.root_id    := NEW.id;
    NEW.generation := 0;
    NEW.path       := ARRAY[NEW.id];
    NEW.eff_generation := 0;
    NEW.is_self_mutation := false;
    RETURN NEW;
  END IF;

  -- FOR SHARE : le parent ne peut pas devenir fantôme / être supprimé pendant la transaction.
  SELECT * INTO p FROM outfits WHERE id = NEW.parent_id FOR SHARE;
  IF NOT FOUND THEN
    -- Lever 23503 ici : sinon outfits_path_chk (évalué AVANT la FK) masquerait l'erreur.
    RAISE EXCEPTION 'parent % introuvable', NEW.parent_id
      USING ERRCODE = 'foreign_key_violation', CONSTRAINT = 'outfits_parent_id_fkey';
  END IF;

  IF p.status <> 'PUBLISHED' OR p.deleted_at IS NOT NULL OR p.mutation_policy = 'CLOSED' THEN
    RAISE EXCEPTION 'parent % non mutable (status=%, policy=%)', p.id, p.status, p.mutation_policy
      USING ERRCODE = 'MU001';
  END IF;

  IF NEW.author_id IS NOT NULL AND p.author_id IS NOT NULL AND NEW.author_id <> p.author_id THEN
    IF EXISTS (SELECT 1 FROM blocks b
               WHERE (b.blocker_id = p.author_id AND b.blocked_id = NEW.author_id)
                  OR (b.blocker_id = NEW.author_id AND b.blocked_id = p.author_id)) THEN
      RAISE EXCEPTION 'mutation impossible : blocage' USING ERRCODE = 'MU002';
    END IF;
    IF (p.mutation_policy = 'FOLLOWERS_ONLY' OR p.visibility = 'FOLLOWERS')
       AND NOT EXISTS (SELECT 1 FROM follows f
                       WHERE f.follower_id = NEW.author_id AND f.followee_id = p.author_id
                         AND f.status = 'ACCEPTED') THEN
      RAISE EXCEPTION 'mutation réservée aux abonnés' USING ERRCODE = 'MU003';
    END IF;
  END IF;

  IF NEW.published_at < p.published_at THEN
    RAISE EXCEPTION 'chronologie invalide : enfant (%) antérieur au parent (%)', NEW.published_at, p.published_at
      USING ERRCODE = 'MU004';
  END IF;

  -- Garde-fou anti-cycle (redondant avec la preuve ci-dessus).
  IF NEW.id = ANY (p.path) THEN
    RAISE EXCEPTION 'cycle détecté : % déjà présent dans la lignée de %', NEW.id, p.id USING ERRCODE = 'MU099';
  END IF;

  NEW.root_id          := p.root_id;
  NEW.generation       := p.generation + 1;
  NEW.path             := p.path || NEW.id;
  -- Génération effective (RECOMMENDATION §5.2) : +1 seulement si l'auteur n'a signé
  -- aucun des 3 ancêtres directs (parent inclus). Neutralise auto-mutation et ping-pong.
  NEW.eff_generation   := p.eff_generation + CASE
    WHEN NEW.author_id IS NOT NULL AND EXISTS (
           SELECT 1 FROM outfits a
            WHERE a.id = ANY (p.path[greatest(1, cardinality(p.path) - 2):])
              AND a.author_id = NEW.author_id)
    THEN 0 ELSE 1 END;
  NEW.is_self_mutation := (NEW.author_id IS NOT NULL AND NEW.author_id = p.author_id);
  RETURN NEW;
END $$;

CREATE TRIGGER outfits_tree_bi
  BEFORE INSERT ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_tree_bi();

CREATE FUNCTION outfits_immutable_bu() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.parent_id    IS DISTINCT FROM OLD.parent_id
     OR NEW.root_id      IS DISTINCT FROM OLD.root_id
     OR NEW.generation   IS DISTINCT FROM OLD.generation
     OR NEW.path         IS DISTINCT FROM OLD.path
     OR NEW.eff_generation IS DISTINCT FROM OLD.eff_generation
     OR NEW.created_txid IS DISTINCT FROM OLD.created_txid
     OR NEW.published_at IS DISTINCT FROM OLD.published_at
     OR NEW.garment_set_hash IS DISTINCT FROM OLD.garment_set_hash
     OR NEW.is_self_mutation IS DISTINCT FROM OLD.is_self_mutation THEN
    RAISE EXCEPTION 'champs d''arbre immuables sur la tenue %', OLD.id USING ERRCODE = 'MU031';
  END IF;
  -- Un fantôme ne ressuscite pas, et l'auteur ne peut jamais être réattribué.
  IF OLD.status = 'GHOST' AND NEW.status <> 'GHOST' THEN
    RAISE EXCEPTION 'un nœud fantôme est définitif (%)', OLD.id USING ERRCODE = 'MU031';
  END IF;
  IF NEW.author_id IS NOT NULL AND NEW.author_id IS DISTINCT FROM OLD.author_id THEN
    RAISE EXCEPTION 'auteur non réattribuable (%)', OLD.id USING ERRCODE = 'MU031';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER outfits_immutable_bu
  BEFORE UPDATE ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_immutable_bu();

-- -----------------------------------------------------------------------------
-- 4. PIÈCES : famille, héritage, survie, verrou de composition
-- -----------------------------------------------------------------------------

CREATE FUNCTION outfit_items_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  o_txid bigint;
  src    outfit_items%ROWTYPE;
BEGIN
  SELECT created_txid INTO o_txid FROM outfits WHERE id = NEW.outfit_id;
  IF FOUND AND o_txid <> txid_current() THEN
    RAISE EXCEPTION 'composition immuable : la tenue % est déjà publiée', NEW.outfit_id USING ERRCODE = 'MU030';
  END IF;

  -- Instantané de la famille depuis la catégorie (D-002).
  SELECT c.family INTO NEW.family
    FROM garments g JOIN categories c ON c.id = g.category_id
   WHERE g.id = NEW.garment_id;
  IF NOT FOUND THEN
    RETURN NEW;  -- la FK garment lèvera 23503
  END IF;
  NEW.is_main := (NEW.family <> 'ACCESSORY');

  IF NEW.inherited_from_item_id IS NULL THEN
    NEW.origin_item_id       := NEW.id;
    NEW.survival_generations := 1;
  ELSE
    SELECT * INTO src FROM outfit_items WHERE id = NEW.inherited_from_item_id;
    IF FOUND THEN
      NEW.origin_item_id       := src.origin_item_id;
      NEW.survival_generations := src.survival_generations + 1;
    END IF;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER outfit_items_bi
  BEFORE INSERT ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_bi();

-- Après publication : aucune modification ni suppression de pièce, sauf la cascade
-- provoquée par la suppression physique de la tenue elle-même (feuille, cf. §6).
CREATE FUNCTION outfit_items_lock_bud() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  o_txid bigint;
BEGIN
  SELECT created_txid INTO o_txid FROM outfits WHERE id = OLD.outfit_id;
  IF NOT FOUND THEN
    -- tenue déjà supprimée dans cette commande : cascade ON DELETE autorisée
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;
  IF o_txid <> txid_current() THEN
    RAISE EXCEPTION 'composition immuable : la tenue % est déjà publiée', OLD.outfit_id USING ERRCODE = 'MU030';
  END IF;
  IF TG_OP = 'UPDATE' AND (NEW.id IS DISTINCT FROM OLD.id OR NEW.outfit_id IS DISTINCT FROM OLD.outfit_id) THEN
    RAISE EXCEPTION 'pièce non déplaçable entre tenues' USING ERRCODE = 'MU030';
  END IF;
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END $$;

CREATE TRIGGER outfit_items_lock_bud
  BEFORE UPDATE OR DELETE ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_lock_bud();

-- -----------------------------------------------------------------------------
-- 5. RÈGLE MUTATION (D-002) — vérifiée au COMMIT (contrainte différée)
-- -----------------------------------------------------------------------------
-- L'API insère la tenue PUIS ses pièces dans la même transaction (create imbriqué
-- Prisma). La validation ne peut donc se faire qu'une fois toutes les pièces posées :
-- CONSTRAINT TRIGGER … DEFERRABLE INITIALLY DEFERRED.

CREATE FUNCTION mutation_validate(p_outfit uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  o           outfits%ROWTYPE;
  n_main      int;
  n_sec       int;
  has_top     boolean;
  has_bottom  boolean;
  has_shoes   boolean;
  n_inherited int;
  inh         outfit_items%ROWTYPE;
  src         outfit_items%ROWTYPE;
  n_shared    int;
BEGIN
  SELECT * INTO o FROM outfits WHERE id = p_outfit;
  IF NOT FOUND THEN RETURN; END IF;  -- supprimée dans la même transaction

  SELECT count(*) FILTER (WHERE is_main),
         count(*) FILTER (WHERE NOT is_main),
         coalesce(bool_or(family IN ('TOP', 'OUTERWEAR')), false),
         coalesce(bool_or(family = 'BOTTOM'), false),
         coalesce(bool_or(family = 'FOOTWEAR'), false),
         count(*) FILTER (WHERE inherited_from_item_id IS NOT NULL)
    INTO n_main, n_sec, has_top, has_bottom, has_shoes, n_inherited
    FROM outfit_items WHERE outfit_id = p_outfit;

  -- Composition (D-002)
  IF n_main NOT BETWEEN 3 AND 6 THEN
    RAISE EXCEPTION 'tenue % : % pièce(s) principale(s), attendu 3 à 6', p_outfit, n_main USING ERRCODE = 'MU010';
  END IF;
  IF n_sec > 4 THEN
    RAISE EXCEPTION 'tenue % : % pièces secondaires, maximum 4', p_outfit, n_sec USING ERRCODE = 'MU011';
  END IF;
  IF NOT (has_top AND has_bottom AND has_shoes) THEN
    RAISE EXCEPTION 'tenue % : il faut au moins un haut (ou couche ext.), un bas et une paire de chaussures', p_outfit
      USING ERRCODE = 'MU012';
  END IF;

  IF o.parent_id IS NULL THEN
    IF n_inherited > 0 THEN
      RAISE EXCEPTION 'tenue racine % : aucune pièce ne peut être héritée', p_outfit USING ERRCODE = 'MU020';
    END IF;
    RETURN;
  END IF;

  -- Mutation : exactement 1 pièce héritée…
  IF n_inherited <> 1 THEN
    RAISE EXCEPTION 'mutation % : % pièce(s) héritée(s), attendu exactement 1', p_outfit, n_inherited
      USING ERRCODE = 'MU021';
  END IF;

  SELECT * INTO inh FROM outfit_items WHERE outfit_id = p_outfit AND inherited_from_item_id IS NOT NULL;
  SELECT * INTO src FROM outfit_items WHERE id = inh.inherited_from_item_id;

  -- …qui provient du PARENT et y est une pièce PRINCIPALE…
  IF src.outfit_id IS DISTINCT FROM o.parent_id OR NOT src.is_main OR NOT inh.is_main THEN
    RAISE EXCEPTION 'mutation % : la pièce héritée doit être une pièce principale du parent %', p_outfit, o.parent_id
      USING ERRCODE = 'MU022';
  END IF;
  -- …et c'est bien le même vêtement.
  IF src.garment_id <> inh.garment_id THEN
    RAISE EXCEPTION 'mutation % : la pièce héritée ne correspond pas au vêtement source', p_outfit
      USING ERRCODE = 'MU023';
  END IF;

  -- Aucune AUTRE pièce principale du parent, même réajoutée depuis le catalogue.
  SELECT count(*) INTO n_shared
    FROM outfit_items c
    JOIN outfit_items pp ON pp.garment_id = c.garment_id
   WHERE c.outfit_id = p_outfit
     AND pp.outfit_id = o.parent_id
     AND pp.is_main;
  IF n_shared <> 1 THEN
    RAISE EXCEPTION 'mutation % : % pièces principales communes avec le parent, une seule peut survivre', p_outfit, n_shared
      USING ERRCODE = 'MU024';
  END IF;
END $$;

CREATE FUNCTION outfits_validate_ct() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM mutation_validate(NEW.id);
  RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER outfits_mutation_rule_ct
  AFTER INSERT ON outfits
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION outfits_validate_ct();

-- -----------------------------------------------------------------------------
-- 6. CYCLE DE VIE : lignée, compteurs synchrones, suppression / fantôme / RGPD
-- -----------------------------------------------------------------------------

-- Code de lignée « MT-XXXX » (Crockford base32 sans I L O U). 4 caractères (≈ 1 M codes),
-- puis 5, 6… si les collisions se répètent.
CREATE FUNCTION lineage_new_code() RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  alphabet constant text := '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  len  int := 4;
  v_code text;
  i    int;
  tries int := 0;
BEGIN
  LOOP
    v_code := 'MT-';
    FOR i IN 1..len LOOP
      v_code := v_code || substr(alphabet, 1 + floor(random() * 32)::int, 1);
    END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM lineages l WHERE l.code = v_code);
    tries := tries + 1;
    IF tries % 3 = 0 THEN len := least(len + 1, 8); END IF;
  END LOOP;
  RETURN v_code;
END $$;

CREATE FUNCTION outfits_after_insert() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.parent_id IS NULL THEN
    INSERT INTO lineages (root_outfit_id, code, is_demo, created_at)
    VALUES (NEW.id, lineage_new_code(), NEW.is_demo, NEW.published_at)
    ON CONFLICT (root_outfit_id) DO NOTHING;
  ELSE
    UPDATE outfits SET children_count = children_count + 1,
                       last_mutated_at = greatest(coalesce(last_mutated_at, NEW.published_at), NEW.published_at)
     WHERE id = NEW.parent_id;
    UPDATE lineages SET last_mutation_at = greatest(coalesce(last_mutation_at, NEW.published_at), NEW.published_at)
     WHERE root_outfit_id = NEW.root_id;
  END IF;
  IF NEW.author_id IS NOT NULL THEN
    UPDATE profiles SET outfits_count  = outfits_count + 1,
                        mutations_count = mutations_count + (NEW.parent_id IS NOT NULL)::int
     WHERE user_id = NEW.author_id;
  END IF;
  -- descendants_count des ancêtres, stats de lignée, XP, notifications : worker asynchrone
  -- déclenché par l'événement outfit.published (cf. DATABASE.md §6).
  RETURN NULL;
END $$;

CREATE TRIGGER outfits_after_insert
  AFTER INSERT ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_after_insert();

CREATE FUNCTION outfits_after_delete() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.parent_id IS NOT NULL THEN
    UPDATE outfits SET children_count = greatest(children_count - 1, 0) WHERE id = OLD.parent_id;
  END IF;
  IF OLD.author_id IS NOT NULL THEN
    UPDATE profiles SET outfits_count  = greatest(outfits_count - 1, 0),
                        mutations_count = greatest(mutations_count - (OLD.parent_id IS NOT NULL)::int, 0)
     WHERE user_id = OLD.author_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER outfits_after_delete
  AFTER DELETE ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_after_delete();

-- Compteurs de pièces : utilisations et héritages (servent au tri « popularité » du catalogue).
CREATE FUNCTION outfit_items_counters_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE garments SET uses_count = uses_count + 1,
                        inherited_count = inherited_count + (NEW.inherited_from_item_id IS NOT NULL)::int
     WHERE id = NEW.garment_id;
  ELSE
    UPDATE garments SET uses_count = greatest(uses_count - 1, 0),
                        inherited_count = greatest(inherited_count - (OLD.inherited_from_item_id IS NOT NULL)::int, 0)
     WHERE id = OLD.garment_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER outfit_items_counters_aid
  AFTER INSERT OR DELETE ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_counters_aid();

-- Compteurs sociaux (MVP : synchrones ; bascule en write-behind Redis si contention, §6).
CREATE FUNCTION social_counters_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  d int := CASE WHEN TG_OP = 'INSERT' THEN 1 ELSE -1 END;
  r record := CASE WHEN TG_OP = 'INSERT' THEN NEW ELSE OLD END;
BEGIN
  IF TG_TABLE_NAME = 'likes' THEN
    UPDATE outfits SET likes_count = greatest(likes_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'saves' THEN
    UPDATE outfits SET saves_count = greatest(saves_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'critiques' THEN
    UPDATE outfits SET critiques_count = greatest(critiques_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'collection_items' THEN
    UPDATE collections SET items_count = greatest(items_count + d, 0) WHERE id = r.collection_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER likes_counters_aid     AFTER INSERT OR DELETE ON likes     FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER saves_counters_aid     AFTER INSERT OR DELETE ON saves     FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER critiques_counters_aid AFTER INSERT OR DELETE ON critiques FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER collection_items_counters_aid AFTER INSERT OR DELETE ON collection_items FOR EACH ROW EXECUTE FUNCTION social_counters_aid();

CREATE FUNCTION follows_counters_aiud() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  -- seuls les abonnements ACCEPTED comptent
  IF TG_OP IN ('DELETE', 'UPDATE') AND OLD.status = 'ACCEPTED' THEN
    UPDATE profiles SET followers_count = greatest(followers_count - 1, 0) WHERE user_id = OLD.followee_id;
    UPDATE profiles SET following_count = greatest(following_count - 1, 0) WHERE user_id = OLD.follower_id;
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') AND NEW.status = 'ACCEPTED' THEN
    UPDATE profiles SET followers_count = followers_count + 1 WHERE user_id = NEW.followee_id;
    UPDATE profiles SET following_count = following_count + 1 WHERE user_id = NEW.follower_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER follows_counters_aiud
  AFTER INSERT OR UPDATE OF status OR DELETE ON follows
  FOR EACH ROW EXECUTE FUNCTION follows_counters_aiud();

-- Bloquer supprime les abonnements dans les deux sens (bloqué = invisible des deux côtés).
CREATE FUNCTION blocks_after_insert() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM follows
   WHERE (follower_id = NEW.blocker_id AND followee_id = NEW.blocked_id)
      OR (follower_id = NEW.blocked_id AND followee_id = NEW.blocker_id);
  RETURN NULL;
END $$;

CREATE TRIGGER blocks_after_insert AFTER INSERT ON blocks FOR EACH ROW EXECUTE FUNCTION blocks_after_insert();

-- Suppression d'une tenue par son auteur ou par la modération.
--  * feuille (aucun enfant)  → suppression PHYSIQUE (pièces, likes… en cascade), puis
--    ramassage des ancêtres fantômes devenus feuilles ;
--  * nœud interne            → NŒUD FANTÔME : l'arbre reste connexe.
-- Retourne les clés de stockage S3 à effacer (rendu de la tenue).
CREATE FUNCTION outfit_delete(p_outfit uuid, p_reason ghost_reason)
RETURNS SETOF text
LANGUAGE plpgsql AS $$
DECLARE
  cur  uuid := p_outfit;
  o    outfits%ROWTYPE;
  key  text;
BEGIN
  SELECT * INTO o FROM outfits WHERE id = cur FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;

  IF EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur) THEN
    p_reason := 'MODERATED';  -- une racine de Daily Drop n'est jamais supprimée physiquement
  END IF;

  SELECT u.storage_key INTO key FROM uploads u WHERE u.id = o.render_upload_id;
  IF key IS NOT NULL THEN RETURN NEXT key; END IF;

  IF NOT EXISTS (SELECT 1 FROM outfits c WHERE c.parent_id = cur)
     AND NOT EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur) THEN
    -- Feuille : suppression physique, puis remontée des fantômes devenus feuilles.
    LOOP
      DELETE FROM outfits WHERE id = cur RETURNING parent_id INTO cur;
      EXIT WHEN cur IS NULL;
      SELECT * INTO o FROM outfits WHERE id = cur FOR UPDATE;
      EXIT WHEN o.status <> 'GHOST'
             OR EXISTS (SELECT 1 FROM outfits c WHERE c.parent_id = cur)
             OR EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur);
    END LOOP;
  ELSE
    -- Nœud interne : fantôme. On garde id, parent, racine, génération, chemin, pièces.
    UPDATE outfits
       SET status = 'GHOST', ghost_reason = p_reason,
           author_id = NULL, caption = NULL, render_upload_id = NULL, canvas = NULL,
           country_code = NULL, deleted_at = coalesce(deleted_at, now()),
           mutation_policy = 'CLOSED', updated_at = now()
     WHERE id = cur;
    -- Les interactions personnelles sur ce nœud disparaissent.
    DELETE FROM likes          WHERE outfit_id = cur;
    DELETE FROM saves          WHERE outfit_id = cur;
    DELETE FROM critiques      WHERE outfit_id = cur;
    DELETE FROM comments       WHERE outfit_id = cur;
    DELETE FROM heritage_thanks WHERE outfit_id = cur;
    DELETE FROM outfit_style_tags WHERE outfit_id = cur;
    -- compteurs d'auteur (le trigger after_delete ne s'applique pas à un fantôme)
    IF o.author_id IS NOT NULL THEN
      UPDATE profiles SET outfits_count  = greatest(outfits_count - 1, 0),
                          mutations_count = greatest(mutations_count - (o.parent_id IS NOT NULL)::int, 0)
       WHERE user_id = o.author_id;
    END IF;
  END IF;
  RETURN;
END $$;

-- Purge RGPD d'un compte (job quotidien sur users_pending_deletion_idx, ou immédiat).
--  1. chaque tenue de l'utilisateur passe par outfit_delete (feuilles d'abord) ;
--  2. ses pièces uploadées : owner_id → NULL (FK) ; si p_withdraw_visuals, statut
--     VISUAL_WITHDRAWN → silhouette grise dans toutes les tenues descendantes ;
--  3. DELETE users → cascade (profil, sessions, likes, follows, dressing, missions…).
-- Retourne les clés S3 à effacer.
CREATE FUNCTION user_purge(p_user uuid, p_withdraw_visuals boolean DEFAULT false)
RETURNS SETOF text
LANGUAGE plpgsql AS $$
DECLARE
  oid uuid;
BEGIN
  FOR oid IN
    SELECT id FROM outfits WHERE author_id = p_user ORDER BY generation DESC, published_at DESC
  LOOP
    RETURN QUERY SELECT outfit_delete(oid, 'ACCOUNT_DELETED');
  END LOOP;

  IF p_withdraw_visuals THEN
    UPDATE garments SET status = 'VISUAL_WITHDRAWN', updated_at = now()
     WHERE owner_id = p_user AND source = 'USER_UPLOAD';
    RETURN QUERY
      SELECT u.storage_key FROM uploads u
        JOIN garments g ON g.image_upload_id = u.id
       WHERE g.owner_id = p_user AND g.source = 'USER_UPLOAD';
  END IF;

  RETURN QUERY
    DELETE FROM uploads
     WHERE owner_id = p_user AND kind IN ('AVATAR', 'BANNER', 'LINEAGE_EXPORT', 'COLLECTION_COVER', 'OUTFIT_RENDER')
    RETURNING storage_key;

  DELETE FROM users WHERE id = p_user;
END $$;

-- -----------------------------------------------------------------------------
-- 7. DAILY DROP (D-003) : pièce imposée et participations
-- -----------------------------------------------------------------------------

CREATE FUNCTION challenges_biu() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
                 WHERE i.id = NEW.imposed_item_id AND i.outfit_id = NEW.root_outfit_id
                   AND i.is_main AND o.parent_id IS NULL) THEN
    RAISE EXCEPTION 'challenge % : la pièce imposée doit être une pièce principale de la racine (G0)', NEW.id
      USING ERRCODE = 'MU041';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER challenges_biu
  BEFORE INSERT OR UPDATE OF root_outfit_id, imposed_item_id ON challenges
  FOR EACH ROW EXECUTE FUNCTION challenges_biu();

-- Participer = muter DIRECTEMENT la racine en gardant la pièce imposée, dans la fenêtre.
CREATE FUNCTION challenge_entries_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  ch challenges%ROWTYPE;
  o  outfits%ROWTYPE;
BEGIN
  SELECT * INTO ch FROM challenges WHERE id = NEW.challenge_id;
  SELECT * INTO o  FROM outfits    WHERE id = NEW.outfit_id;
  IF o.parent_id IS DISTINCT FROM ch.root_outfit_id
     OR o.author_id IS DISTINCT FROM NEW.user_id
     OR o.published_at < ch.starts_at OR o.published_at >= ch.ends_at
     OR ch.status IN ('CANCELLED')
     OR NOT EXISTS (SELECT 1 FROM outfit_items i
                    WHERE i.outfit_id = o.id AND i.inherited_from_item_id = ch.imposed_item_id) THEN
    RAISE EXCEPTION 'participation invalide au challenge %', ch.id USING ERRCODE = 'MU040';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER challenge_entries_bi
  BEFORE INSERT ON challenge_entries
  FOR EACH ROW EXECUTE FUNCTION challenge_entries_bi();

CREATE FUNCTION challenge_entries_counter_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE challenges
     SET participants_count = greatest(participants_count + CASE WHEN TG_OP = 'INSERT' THEN 1 ELSE -1 END, 0)
   WHERE id = CASE WHEN TG_OP = 'INSERT' THEN NEW.challenge_id ELSE OLD.challenge_id END;
  RETURN NULL;
END $$;

CREATE TRIGGER challenge_entries_counter_aid
  AFTER INSERT OR DELETE ON challenge_entries
  FOR EACH ROW EXECUTE FUNCTION challenge_entries_counter_aid();

-- -----------------------------------------------------------------------------
-- 8. RECALCULS (worker / réparation) — idempotents
-- -----------------------------------------------------------------------------

-- descendants_count de tous les nœuds d'un arbre, en une passe ensembliste.
CREATE FUNCTION lineage_refresh_descendants(p_root uuid) RETURNS void
LANGUAGE sql AS $$
  WITH counts AS (
    SELECT a.anc AS id, count(*) - 1 AS n
      FROM outfits o, unnest(o.path) AS a(anc)
     WHERE o.root_id = p_root
     GROUP BY a.anc)
  UPDATE outfits t SET descendants_count = c.n
    FROM counts c
   WHERE t.id = c.id AND t.descendants_count IS DISTINCT FROM c.n;
$$;

-- Statistiques d'un arbre (Fashion DNA).
CREATE FUNCTION lineage_refresh_stats(p_root uuid) RETURNS void
LANGUAGE sql AS $$
  WITH t AS (SELECT * FROM outfits WHERE root_id = p_root),
  surv AS (
    SELECT i.origin_item_id, max(i.survival_generations) AS gens
      FROM outfit_items i JOIN t ON t.id = i.outfit_id
     WHERE i.is_main
     GROUP BY i.origin_item_id
     ORDER BY gens DESC, i.origin_item_id
     LIMIT 1)
  UPDATE lineages l SET
    node_count     = (SELECT count(*) FROM t),
    max_generation = (SELECT max(generation) FROM t),
    stylist_count  = (SELECT count(DISTINCT author_id) FROM t),
    country_count  = (SELECT count(DISTINCT country_code) FROM t),
    leaf_count     = (SELECT count(*) FROM t WHERE children_count = 0),
    mutations_24h  = (SELECT count(*) FROM t WHERE parent_id IS NOT NULL AND published_at > now() - interval '24 hours'),
    top_survivor_item_id = (SELECT origin_item_id FROM surv),
    top_survivor_gens    = coalesce((SELECT gens FROM surv), 1),
    stats_computed_at    = now()
  WHERE l.root_outfit_id = p_root;
$$;

-- -----------------------------------------------------------------------------
-- 9. TABLE DE FERMETURE VIRTUELLE (demande de 10, RECOMMENDATION §5.2)
-- -----------------------------------------------------------------------------
-- Pas de table physique : chaque path contient déjà tous les ancêtres du nœud. La vue
-- donne exactement (ancestor_id, descendant_id, depth ≥ 1) pour les requêtes Influence.
-- Si le batch Influence devient trop lent (> 1 M tenues), la matérialiser :
--   CREATE MATERIALIZED VIEW outfit_closure_mv AS SELECT * FROM outfit_closure;
--   + index (ancestor_id, depth) et (descendant_id) ; REFRESH … CONCURRENTLY nocturne.
CREATE VIEW outfit_closure AS
SELECT a.anc                      AS ancestor_id,
       o.id                       AS descendant_id,
       (o.generation + 1 - a.ord)::int AS depth
  FROM outfits o
 CROSS JOIN LATERAL unnest(o.path) WITH ORDINALITY AS a(anc, ord)
 WHERE a.ord <= o.generation;      -- exclut le nœud lui-même (depth 0)

-- -----------------------------------------------------------------------------
-- 10. RECOMMANDATION — pgvector (extension créée par la migration Prisma : extensions = [vector])
-- -----------------------------------------------------------------------------
-- Vecteur de style valide : 13 composantes ≥ 0 de somme 1 (tolérance flottante).
CREATE FUNCTION mu_style_vec_ok(v vector) RETURNS boolean
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT vector_dims(v) = 13
     AND (SELECT bool_and(x >= 0) AND abs(sum(x) - 1) < 1e-3 FROM unnest(v::real[]) AS t(x));
$$;

ALTER TABLE outfit_features ADD CONSTRAINT outfit_features_style_chk CHECK (mu_style_vec_ok(style) AND dominant BETWEEN 0 AND 12);
-- Le goût peut être nul (nouvel utilisateur) : somme 0 ou 1.
ALTER TABLE user_taste ADD CONSTRAINT user_taste_vec_chk
  CHECK (vector_dims(vec) = 13 AND mass >= 0);

-- Source STYLE du feed : ORDER BY style <=> :taste (cosinus). HNSW (pgvector ≥ 0.5).
-- ⚠ Index NON PARTIEL inconnu de Prisma : `prisma migrate diff` propose de le supprimer
--   (comme tout index plein absent du schéma). Retirer la ligne DROP INDEX
--   "outfit_features_style_hnsw" de chaque migration générée (cf. DATABASE.md §12).
CREATE INDEX outfit_features_style_hnsw ON outfit_features USING hnsw (style vector_cosine_ops);
