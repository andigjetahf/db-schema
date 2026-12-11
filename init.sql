-- ==============================================================================
-- VM 4: Dedicated PostgreSQL Database Bootstrap Script
-- ==============================================================================

CREATE TYPE "Role" AS ENUM ('ADMIN', 'USER');
CREATE TYPE "InstanceStatus" AS ENUM ('PROVISIONING', 'RUNNING', 'STOPPING', 'STOPPED', 'EXPIRED', 'FAILED');
CREATE TYPE "ReviewStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
CREATE TYPE "ChallengeAccessStatus" AS ENUM ('NORMAL', 'BLOCKED');
CREATE TYPE "TeamType" AS ENUM ('RED', 'PURPLE', 'BLUE');
CREATE TYPE "TeamVerdictStatus" AS ENUM ('PENDING', 'WON', 'LOST');
CREATE TYPE "NotificationTargetType" AS ENUM ('ALL', 'LEVEL', 'CHALLENGE', 'TEAM');
CREATE TYPE "NotificationSeverity" AS ENUM ('INFO', 'SUCCESS', 'WARNING', 'URGENT');
CREATE TYPE "ReportCategory" AS ENUM ('VIOLATION', 'BUG');
CREATE TYPE "ReportStatus" AS ENUM ('OPEN', 'REVIEWING', 'RESOLVED', 'DISMISSED');

CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(36) PRIMARY KEY,
    username VARCHAR(100) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    "displayName" VARCHAR(255) NOT NULL,
    role "Role" DEFAULT 'USER' NOT NULL,
    level VARCHAR(32) DEFAULT 'Easy' NOT NULL,
    "preferredNode" VARCHAR(32) DEFAULT 'AUTO' NOT NULL,
    "assignedNode" VARCHAR(32),
    team "TeamType",
    "isTester" BOOLEAN DEFAULT false NOT NULL,
    "convertedPoints" INTEGER DEFAULT 0 NOT NULL,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS sessions (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE,
    "tokenHash" VARCHAR(255) NOT NULL,
    "ipAddress" VARCHAR(45),
    "userAgent" TEXT,
    "expiresAt" TIMESTAMP WITH TIME ZONE NOT NULL,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS challenges (
    id VARCHAR(36) PRIMARY KEY,
    slug VARCHAR(100) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    category VARCHAR(100) DEFAULT 'Web Security' NOT NULL,
    difficulty VARCHAR(50) DEFAULT 'Medium' NOT NULL,
    points INTEGER DEFAULT 500 NOT NULL,
    "isEnabled" BOOLEAN DEFAULT true NOT NULL,
    "targetTeam" "TeamType",
    "runtimeType" VARCHAR(32) DEFAULT 'PROXMOX_CT' NOT NULL,
    "proxmoxNode" VARCHAR(32) DEFAULT 'AUTO' NOT NULL,
    "templateNode" VARCHAR(32),
    "templateId" INTEGER DEFAULT 101 NOT NULL,
    "cpuCores" INTEGER DEFAULT 1 NOT NULL,
    "ramMB" INTEGER DEFAULT 1024 NOT NULL,
    "diskGB" INTEGER DEFAULT 8 NOT NULL,
    "storagePool" VARCHAR(64) DEFAULT 'local-lvm' NOT NULL,
    "connectionType" VARCHAR(16) DEFAULT 'HTTP' NOT NULL,
    "dockerImage" VARCHAR(255) DEFAULT 'bkimminich/juice-shop:v16.0.0' NOT NULL,
    "internalPort" INTEGER DEFAULT 3000 NOT NULL,
    links JSONB DEFAULT '[]'::jsonb NOT NULL,
    "verificationType" VARCHAR(32) DEFAULT 'FLAG' NOT NULL,
    flag VARCHAR(512),
    "dynamicFlag" BOOLEAN DEFAULT false NOT NULL,
    "flagCaseSensitive" BOOLEAN DEFAULT true NOT NULL,
    "autoCheckType" VARCHAR(32) DEFAULT 'HTTP_API' NOT NULL,
    "autoCheckConfig" JSONB DEFAULT '{}'::jsonb NOT NULL,
    "manualInstructions" TEXT,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS instances (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE CASCADE NOT NULL,
    vmid INTEGER UNIQUE,
    "lastVmid" INTEGER,
    "proxmoxNode" VARCHAR(32),
    "ipAddress" VARCHAR(45),
    "connectionUrl" VARCHAR(255),
    "containerId" VARCHAR(100) UNIQUE,
    "containerName" VARCHAR(150) UNIQUE NOT NULL,
    subdomain VARCHAR(150) UNIQUE NOT NULL,
    "hostUrl" VARCHAR(255) NOT NULL,
    "remoteNodeIp" VARCHAR(45) NOT NULL,
    "internalPort" INTEGER DEFAULT 3000 NOT NULL,
    status "InstanceStatus" DEFAULT 'PROVISIONING' NOT NULL,
    "attemptNumber" INTEGER DEFAULT 1 NOT NULL,
    "extensionsCount" INTEGER DEFAULT 0 NOT NULL,
    "stopReason" VARCHAR(64),
    "dynamicFlag" VARCHAR(512),
    "verifyToken" VARCHAR(128) UNIQUE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "startedAt" TIMESTAMP WITH TIME ZONE,
    "expiresAt" TIMESTAMP WITH TIME ZONE NOT NULL,
    "stoppedAt" TIMESTAMP WITH TIME ZONE
);

CREATE TABLE IF NOT EXISTS submissions (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE CASCADE NOT NULL,
    "instanceId" VARCHAR(36),
    flag VARCHAR(255) NOT NULL,
    "verificationMethod" VARCHAR(32) DEFAULT 'FLAG' NOT NULL,
    points INTEGER NOT NULL,
    "scoreBreakdown" JSONB DEFAULT '{}'::jsonb NOT NULL,
    notes TEXT,
    "reviewedById" VARCHAR(36),
    "solvedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("userId", "challengeId")
);

CREATE TABLE IF NOT EXISTS team_challenge_projects (
    id VARCHAR(36) PRIMARY KEY,
    team "TeamType" NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE SET NULL,
    "uploadedById" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "pdfFileName" VARCHAR(255) NOT NULL,
    "pdfMimeType" VARCHAR(100) DEFAULT 'application/pdf' NOT NULL,
    "pdfSizeBytes" INTEGER NOT NULL,
    "pdfData" BYTEA NOT NULL,
    status "TeamVerdictStatus" DEFAULT 'PENDING' NOT NULL,
    "totalPointsAwarded" INTEGER DEFAULT 0 NOT NULL,
    "pointsPerMember" INTEGER DEFAULT 0 NOT NULL,
    "memberCountAtVerdict" INTEGER DEFAULT 0 NOT NULL,
    "adminNotes" TEXT,
    "reviewedById" VARCHAR(36),
    "reviewedAt" TIMESTAMP WITH TIME ZONE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS team_point_awards (
    id VARCHAR(36) PRIMARY KEY,
    "projectId" VARCHAR(36) REFERENCES team_challenge_projects(id) ON DELETE CASCADE NOT NULL,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    team "TeamType" NOT NULL,
    "challengeId" VARCHAR(36),
    points INTEGER NOT NULL,
    note TEXT,
    "awardedById" VARCHAR(36),
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("projectId", "userId")
);

CREATE TABLE IF NOT EXISTS verification_requests (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE CASCADE NOT NULL,
    "instanceId" VARCHAR(36),
    status "ReviewStatus" DEFAULT 'PENDING' NOT NULL,
    "submissionUrl" TEXT,
    notes TEXT NOT NULL,
    "reviewerNotes" TEXT,
    "reviewedById" VARCHAR(36),
    "reviewedAt" TIMESTAMP WITH TIME ZONE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS point_adjustments (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "deltaPoints" INTEGER NOT NULL,
    reason TEXT NOT NULL,
    "createdById" VARCHAR(36),
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS point_conversions (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "settlementDate" VARCHAR(64) NOT NULL,
    "pointsConverted" INTEGER NOT NULL,
    "copperAwarded" DOUBLE PRECISION NOT NULL,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("userId", "settlementDate")
);

CREATE TABLE IF NOT EXISTS challenge_user_access (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE CASCADE NOT NULL,
    status "ChallengeAccessStatus" DEFAULT 'NORMAL' NOT NULL,
    "penaltyPoints" INTEGER DEFAULT 0 NOT NULL,
    reason TEXT,
    "blockedAt" TIMESTAMP WITH TIME ZONE,
    "unblockedAt" TIMESTAMP WITH TIME ZONE,
    "unblockedById" VARCHAR(36),
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("userId", "challengeId")
);

CREATE TABLE IF NOT EXISTS team_challenge_projects (
    id VARCHAR(36) PRIMARY KEY,
    team "TeamType" NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE SET NULL,
    "uploadedById" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "pdfFileName" VARCHAR(255) NOT NULL,
    "pdfMimeType" VARCHAR(100) DEFAULT 'application/pdf' NOT NULL,
    "pdfSizeBytes" INTEGER NOT NULL,
    "pdfData" BYTEA NOT NULL,
    status "TeamVerdictStatus" DEFAULT 'PENDING' NOT NULL,
    "totalPointsAwarded" INTEGER DEFAULT 0 NOT NULL,
    "pointsPerMember" INTEGER DEFAULT 0 NOT NULL,
    "memberCountAtVerdict" INTEGER DEFAULT 0 NOT NULL,
    "adminNotes" TEXT,
    "reviewedById" VARCHAR(36),
    "reviewedAt" TIMESTAMP WITH TIME ZONE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS team_point_awards (
    id VARCHAR(36) PRIMARY KEY,
    "projectId" VARCHAR(36) REFERENCES team_challenge_projects(id) ON DELETE CASCADE NOT NULL,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    team "TeamType" NOT NULL,
    "challengeId" VARCHAR(36),
    points INTEGER NOT NULL,
    note TEXT,
    "awardedById" VARCHAR(36),
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("projectId", "userId")
);

CREATE TABLE IF NOT EXISTS system_settings (
    id VARCHAR(36) PRIMARY KEY,
    "maintenanceEnabled" BOOLEAN DEFAULT false NOT NULL,
    "maintenanceMessage" TEXT,
    "maintenanceUpdatedBy" VARCHAR(120),
    "maintenanceUpdatedAt" TIMESTAMP WITH TIME ZONE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS notifications (
    id VARCHAR(36) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    severity "NotificationSeverity" DEFAULT 'INFO' NOT NULL,
    "targetType" "NotificationTargetType" DEFAULT 'ALL' NOT NULL,
    "targetLevel" VARCHAR(32),
    "targetChallengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE SET NULL,
    "targetTeam" "TeamType",
    "isActive" BOOLEAN DEFAULT true NOT NULL,
    "expiresAt" TIMESTAMP WITH TIME ZONE,
    "createdById" VARCHAR(36) NOT NULL,
    "createdByName" VARCHAR(255) NOT NULL,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS notification_reads (
    id VARCHAR(36) PRIMARY KEY,
    "notificationId" VARCHAR(36) REFERENCES notifications(id) ON DELETE CASCADE NOT NULL,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    "readAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    UNIQUE ("notificationId", "userId")
);

CREATE TABLE IF NOT EXISTS bug_reports (
    id VARCHAR(36) PRIMARY KEY,
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
    category "ReportCategory" DEFAULT 'BUG' NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    "challengeId" VARCHAR(36) REFERENCES challenges(id) ON DELETE SET NULL,
    "pageContext" TEXT,
    "pdfFileName" VARCHAR(255),
    "pdfMimeType" VARCHAR(100),
    "pdfSizeBytes" INTEGER,
    "pdfData" BYTEA,
    status "ReportStatus" DEFAULT 'OPEN' NOT NULL,
    "adminReply" TEXT,
    "reviewedById" VARCHAR(36),
    "reviewedByName" VARCHAR(255),
    "reviewedAt" TIMESTAMP WITH TIME ZONE,
    "createdAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL
);

-- Seed default OWASP Juice Shop target
INSERT INTO challenges (id, slug, name, description, category, difficulty, points, "dockerImage", "internalPort")
VALUES (
    'juice-shop-default-uuid',
    'owasp-juice-shop',
    'OWASP Juice Shop',
    'Modern and sophisticated insecure web application designed for security trainings and CTF competitions. Covers the entire OWASP Top 10 vulnerabilities.',
    'Web Exploitation',
    'Medium',
    500,
    'bkimminich/juice-shop:v16.0.0',
    3000
) ON CONFLICT (slug) DO NOTHING;

