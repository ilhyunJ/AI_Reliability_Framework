/*
==================================================================
AI 작업 로깅 시스템 (TB_AI_WorkLog)
==================================================================
목적: AI의 모든 작업을 추적하여 신뢰성 확보
위치: DB_Scripts\AI_Systems\AI_WorkLog_System.sql

작성일: 2025-12-30
프로젝트: Stock_AI_Partner
목표: 5년 1000억원
==================================================================
*/

-- ═══════════════════════════════════════════════════════════
-- 1. TB_AI_WorkLog 테이블 생성
-- ═══════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TB_AI_WorkLog')
BEGIN
    CREATE TABLE TB_AI_WorkLog (
        LogID           INT IDENTITY(1,1) PRIMARY KEY,
        LogDate         DATETIME2(3) DEFAULT SYSDATETIME(),
        SessionID       VARCHAR(50) NOT NULL,           -- AI 세션 식별자
        WorkType        VARCHAR(20) NOT NULL,           -- 작업 유형
        Category        VARCHAR(50),                    -- 카테고리
        ObjectName      VARCHAR(200),                   -- 대상 객체명
        ActionTaken     NVARCHAR(500),                  -- 수행한 작업
        SQLCommand      NVARCHAR(MAX),                  -- 실행한 SQL
        ValidationDone  CHAR(1) DEFAULT 'N',            -- 사전 검증 여부
        ErrorOccurred   CHAR(1) DEFAULT 'N',            -- 오류 발생 여부
        ErrorMessage    NVARCHAR(MAX),                  -- 오류 메시지
        AssumptionMade  CHAR(1) DEFAULT 'N',            -- 추측 기반 작업 여부
        AssumptionDesc  NVARCHAR(500),                  -- 추측 내용
        Duration_MS     INT,                            -- 소요 시간
        Result          NVARCHAR(MAX),                  -- 작업 결과
        
        INDEX IX_LogDate (LogDate DESC),
        INDEX IX_SessionID (SessionID),
        INDEX IX_ErrorOccurred (ErrorOccurred) WHERE ErrorOccurred = 'Y'
    );
    
    PRINT '✅ TB_AI_WorkLog 테이블 생성 완료';
END
ELSE
BEGIN
    PRINT '⚠️  TB_AI_WorkLog 테이블이 이미 존재합니다';
END
GO

-- ═══════════════════════════════════════════════════════════
-- 2. TB_AI_ValidationMetrics 테이블 생성
-- ═══════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TB_AI_ValidationMetrics')
BEGIN
    CREATE TABLE TB_AI_ValidationMetrics (
        MetricID        INT IDENTITY(1,1) PRIMARY KEY,
        MetricDate      DATE DEFAULT CAST(GETDATE() AS DATE),
        SessionID       VARCHAR(50),
        
        TotalTasks      INT DEFAULT 0,
        ValidatedTasks  INT DEFAULT 0,
        TotalErrors     INT DEFAULT 0,
        AssumptionErrors INT DEFAULT 0,
        
        ValidationRate  DECIMAL(5,2),
        ErrorRate       DECIMAL(5,2),
        
        UpdatedAt       DATETIME2(3) DEFAULT SYSDATETIME(),
        
        UNIQUE (MetricDate, SessionID)
    );
    
    PRINT '✅ TB_AI_ValidationMetrics 테이블 생성 완료';
END
ELSE
BEGIN
    PRINT '⚠️  TB_AI_ValidationMetrics 테이블이 이미 존재합니다';
END
GO

-- ═══════════════════════════════════════════════════════════
-- 3. USP_AI_WorkLog 프로시저
-- ═══════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.ROUTINES WHERE ROUTINE_NAME = 'USP_AI_WorkLog')
    DROP PROCEDURE USP_AI_WorkLog;
GO

CREATE PROCEDURE USP_AI_WorkLog
    @JOB_TYPE       VARCHAR(20),        -- 'LOG', 'QUERY', 'METRICS'
    @SessionID      VARCHAR(50) = NULL,
    @WorkType       VARCHAR(20) = NULL,
    @ObjectName     VARCHAR(200) = NULL,
    @ActionTaken    NVARCHAR(500) = NULL,
    @ValidationDone CHAR(1) = 'N',
    @ErrorOccurred  CHAR(1) = 'N',
    @ErrorMessage   NVARCHAR(MAX) = NULL,
    @AssumptionMade CHAR(1) = 'N',
    @AssumptionDesc NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    IF @JOB_TYPE = 'LOG'
    BEGIN
        INSERT INTO TB_AI_WorkLog (
            SessionID, WorkType, ObjectName, ActionTaken,
            ValidationDone, ErrorOccurred, ErrorMessage,
            AssumptionMade, AssumptionDesc
        )
        VALUES (
            ISNULL(@SessionID, 'DEFAULT'), @WorkType, @ObjectName, @ActionTaken,
            @ValidationDone, @ErrorOccurred, @ErrorMessage,
            @AssumptionMade, @AssumptionDesc
        );
        
        SELECT 'SUCCESS' AS Status, SCOPE_IDENTITY() AS LogID;
        RETURN;
    END
    
    IF @JOB_TYPE = 'QUERY'
    BEGIN
        SELECT TOP 100
            LogID,
            CONVERT(VARCHAR(19), LogDate, 120) AS LogDate,
            SessionID,
            WorkType,
            ObjectName,
            ActionTaken,
            ValidationDone,
            ErrorOccurred,
            AssumptionMade
        FROM TB_AI_WorkLog
        WHERE (@SessionID IS NULL OR SessionID = @SessionID)
        ORDER BY LogDate DESC;
        RETURN;
    END
    
    IF @JOB_TYPE = 'METRICS'
    BEGIN
        SELECT 
            CAST(LogDate AS DATE) AS MetricDate,
            COUNT(*) AS TotalTasks,
            SUM(CASE WHEN ValidationDone = 'Y' THEN 1 ELSE 0 END) AS ValidatedTasks,
            SUM(CASE WHEN ErrorOccurred = 'Y' THEN 1 ELSE 0 END) AS TotalErrors,
            CAST(100.0 * SUM(CASE WHEN ValidationDone = 'Y' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS ValidationRate,
            CAST(100.0 * SUM(CASE WHEN ErrorOccurred = 'Y' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS ErrorRate
        FROM TB_AI_WorkLog
        WHERE (@SessionID IS NULL OR SessionID = @SessionID)
        GROUP BY CAST(LogDate AS DATE)
        ORDER BY MetricDate DESC;
        RETURN;
    END
END
GO

PRINT '✅ USP_AI_WorkLog 프로시저 생성 완료';
GO

-- ═══════════════════════════════════════════════════════════
-- 4. 사용 예시
-- ═══════════════════════════════════════════════════════════

PRINT '';
PRINT '═══════════════════════════════════════════════════════════';
PRINT 'AI 작업 로깅 시스템 설치 완료';
PRINT '═══════════════════════════════════════════════════════════';
PRINT '';
PRINT '사용 예시:';
PRINT '';
PRINT '-- 작업 기록';
PRINT 'EXEC USP_AI_WorkLog @JOB_TYPE=''LOG'', @SessionID=''20251230_001'',';
PRINT '    @WorkType=''CREATE_PROC'', @ValidationDone=''Y'';';
PRINT '';
PRINT '-- 작업 내역 조회';
PRINT 'EXEC USP_AI_WorkLog @JOB_TYPE=''QUERY'';';
PRINT '';
PRINT '-- 메트릭 조회';
PRINT 'EXEC USP_AI_WorkLog @JOB_TYPE=''METRICS'';';
PRINT '';
PRINT '확인:';
PRINT 'SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME LIKE ''TB_AI%''';
PRINT '';
