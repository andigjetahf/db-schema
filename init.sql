-- ==============================================================================
-- VM 4: Dedicated PostgreSQL Database Bootstrap Script
-- Canonical Prisma schema: core-backend/prisma/schema.prisma (synced via db push)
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
    "userId" VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE NOT NULL,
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

-- Seed 10 OWASP Juice Shop v16.0.0 1-Star Starter Challenges (Easy / Auto-Verify)
INSERT INTO challenges (
    id, slug, name, description, category, difficulty, points, "isEnabled",
    "runtimeType", "proxmoxNode", "connectionType", "dockerImage", "internalPort",
    "cpuCores", "ramMB", "diskGB", "verificationType", "autoCheckType", "autoCheckConfig"
)
VALUES
(
    'juice-01-score-board-uuid',
    'juice-01-score-board',
    '1. Score Board',
    'Gjeni faqen e fshehur të tabelës së pikëve (/score-board) duke inspektuar kodin burimor të faqes ose skedarët JavaScript (main.js) me DevTools të shfletuesit.',
    'Miscellaneous',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"scoreBoardChallenge"}'::jsonb
),
(
    'juice-02-dom-xss-uuid',
    'juice-02-dom-xss',
    '2. DOM XSS',
    'Kryeni një sulm Cross-Site Scripting (DOM-based) përmes fushës së kërkimit në krye të faqes (p.sh. duke përdorur një tag <iframe src="javascript:alert(''xss'')">).',
    'XSS',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"localXssChallenge"}'::jsonb
),
(
    'juice-03-bonus-payload-uuid',
    'juice-03-bonus-payload',
    '3. Bonus Payload',
    'Përdorni të njëjtën fushë kërkimi (DOM XSS) në krye të faqes për të injektuar luajtësin muzikor të SoundCloud-it me këtë payload: <iframe width="100%" height="166" scrolling="no" frameborder="no" allow="autoplay" src="https://w.soundcloud.com/player/?url=https%3A//api.soundcloud.com/tracks/771984076&color=%23ff5500&auto_play=true&hide_related=false&show_comments=true&show_user=true&show_reposts=false&show_teaser=true"></iframe>',
    'XSS',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"xssBonusChallenge"}'::jsonb
),
(
    'juice-04-privacy-policy-uuid',
    'juice-04-privacy-policy',
    '4. Privacy Policy',
    'Lexoni politikën e privatësisë së dyqanit: duhet të regjistroheni, të hyni në llogari dhe të hapni faqen e privatësisë (Privacy Policy) nga menuja e përdoruesit.',
    'Miscellaneous',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"privacyPolicyChallenge"}'::jsonb
),
(
    'juice-05-error-handling-uuid',
    'juice-05-error-handling',
    '5. Error Handling',
    'Provokoni një gabim në server që nuk trajtohet siç duhet, duke bërë që aplikacioni të shfaqë një stack trace të plotë (p.sh. duke dërguar një apostrof '' te fusha e hyrjes/login).',
    'Security Misconfiguration',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"errorHandlingChallenge"}'::jsonb
),
(
    'juice-06-confidential-document-uuid',
    'juice-06-confidential-document',
    '6. Confidential Document',
    'Gjeni dhe aksesoni një dokument konfidencial të kompanisë brenda direktorisë publike /ftp të faqes.',
    'Sensitive Data Exposure',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"confidentialDocumentChallenge"}'::jsonb
),
(
    'juice-07-zero-stars-uuid',
    'juice-07-zero-stars',
    '7. Zero Stars',
    'Jepni një vlerësim (feedback) me 0 yje te faqja Customer Feedback, duke anashkaluar kufizimin e ndërfaqes (p.sh. përmes DevTools ose Burp Suite).',
    'Improper Input Validation',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"zeroStarsChallenge"}'::jsonb
),
(
    'juice-08-repetitive-registration-uuid',
    'juice-08-repetitive-registration',
    '8. Repetitive Registration',
    'Regjistroni një përdorues të ri duke anashkaluar kontrollin që fjalëkalimi dhe përsëritja e tij të jenë të njëjta (duke manipuluar kërkesën HTTP).',
    'Improper Input Validation',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"repetitiveRegistrationChallenge"}'::jsonb
),
(
    'juice-09-outdated-allowlist-uuid',
    'juice-09-outdated-allowlist',
    '9. Outdated Allowlist',
    'Ridrejtoni veten në një faqe të jashtme duke shfrytëzuar një URL të vjetër kriptomonedhash që lejohet ende nga sistemi i ridrejtimit (/redirect?to=...).',
    'Unvalidated Redirects',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"redirectCryptoCurrencyChallenge"}'::jsonb
),
(
    'juice-10-bully-chatbot-uuid',
    'juice-10-bully-chatbot',
    '10. Bully Chatbot',
    'Merrni një kod kuponi falas nga chatbot-i i faqes (Support Chat) duke i kërkuar me këmbëngulje derisa ai të dorëzohet.',
    'Miscellaneous',
    'Easy',
    100,
    true,
    'DOCKER',
    'AUTO',
    'HTTP',
    'bkimminich/juice-shop:v16.0.0',
    3000,
    1,
    1024,
    8,
    'AUTO_CHECK',
    'HTTP_API',
    '{"path":"/api/Challenges","method":"GET","expectedStatus":200,"juiceShopMode":true,"juiceShopMinSolved":1,"juiceShopChallengeKey":"bullyChatbotChallenge"}'::jsonb
)
ON CONFLICT (slug) DO NOTHING;

