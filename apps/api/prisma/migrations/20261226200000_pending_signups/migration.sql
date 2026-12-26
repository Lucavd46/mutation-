-- D-061 : inscriptions en attente du code reçu par e-mail. Table nouvelle, aucune table existante modifiée.
CREATE TABLE "pending_signups" (
    "email" TEXT NOT NULL,
    "handle" TEXT NOT NULL,
    "display_name" TEXT,
    "password_hash" TEXT NOT NULL,
    "birth_date" DATE NOT NULL,
    "locale" TEXT NOT NULL,
    "universes" TEXT[],
    "terms_version" TEXT NOT NULL,
    "code_hash" TEXT NOT NULL,
    "attempts" SMALLINT NOT NULL DEFAULT 5,
    "code_expires_at" TIMESTAMPTZ(3) NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "pending_signups_pkey" PRIMARY KEY ("email")
);

CREATE INDEX "pending_signups_expires_at_idx" ON "pending_signups"("expires_at");

-- Hors Prisma (DATABASE.md §12) : mêmes garanties que `users`, et jamais un jour de naissance (D-030).
ALTER TABLE "pending_signups"
  ADD CONSTRAINT pending_signups_email_normalized_chk CHECK (email = lower(email) AND email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  ADD CONSTRAINT pending_signups_birth_month_chk CHECK (EXTRACT(DAY FROM birth_date) = 1),
  ADD CONSTRAINT pending_signups_attempts_chk CHECK (attempts >= 0);
