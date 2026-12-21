-- Les deux photos de Wikimedia Commons conservent leurs licences après détourage.
ALTER TYPE "license_source" ADD VALUE IF NOT EXISTS 'CC_BY_4_0';
ALTER TYPE "license_source" ADD VALUE IF NOT EXISTS 'CC_BY_SA_4_0';
