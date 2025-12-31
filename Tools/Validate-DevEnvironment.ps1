<#
.SYNOPSIS
    Stock_AI_Partner 개발환경 검증 스크립트
.DESCRIPTION
    AI 신뢰성 확보를 위한 개발환경 검증 및 진단
.EXAMPLE
    .\Tools\Validate-DevEnvironment.ps1
    .\Tools\Validate-DevEnvironment.ps1 -ShowDetails
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$ProjectRoot = "D:\My_Project\Stock_AI_Partner",
    
    [Parameter(Mandatory=$false)]
    [switch]$ShowDetails,
    
    [Parameter(Mandatory=$false)]
    [switch]$FixIssues
)

$ErrorActionPreference = "Stop"

# 프로젝트 루트 기준 스크립트 경로
$InspectDBScript = Join-Path $ProjectRoot "Scripts\Inspect-DB.ps1"

# 스크립트 존재 확인
if (-not (Test-Path $InspectDBScript)) {
    Write-Host "❌ Inspect-DB.ps1을 찾을 수 없습니다: $InspectDBScript" -ForegroundColor Red
    exit 1
}

# 색상 출력 함수
function Write-Success { param($msg) Write-Host "✅ $msg" -ForegroundColor Green }
function Write-Warn { param($msg) Write-Host "⚠️  $msg" -ForegroundColor Yellow }
function Write-Fail { param($msg) Write-Host "❌ $msg" -ForegroundColor Red }
function Write-Info { param($msg) Write-Host "ℹ️  $msg" -ForegroundColor Cyan }
function Write-Section { 
    param($msg) 
    Write-Host "`n═══════════════════════════════════════════" -ForegroundColor Magenta
    Write-Host "  $msg" -ForegroundColor Magenta
    Write-Host "═══════════════════════════════════════════`n" -ForegroundColor Magenta 
}

# 결과 저장용
$script:ValidationResults = @{
    Timestamp = Get-Date
    Passed = @()
    Failed = @()
    Warnings = @()
    Metrics = @{}
}

function Test-DatabaseConnection {
    Write-Section "1. 데이터베이스 연결 검증"
    
    try {
        $result = & $InspectDBScript exec "SELECT @@VERSION AS SqlVersion, DB_NAME() AS CurrentDB" 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            Write-Success "데이터베이스 연결 성공"
            $script:ValidationResults.Passed += "DB Connection"
            if ($ShowDetails) { Write-Host $result }
            return $true
        } else {
            Write-Fail "데이터베이스 연결 실패"
            $script:ValidationResults.Failed += "DB Connection"
            return $false
        }
    } catch {
        Write-Fail "데이터베이스 연결 오류: $_"
        $script:ValidationResults.Failed += "DB Connection"
        return $false
    }
}

function Test-DevMemoryStructure {
    Write-Section "2. TB_Dev_Memory 필수 항목 검증"
    
    $requiredKeys = @('PROJECT_STATUS', 'NEXT_PLAN', 'KEY_RULES')
    $missingKeys = @()
    
    foreach ($key in $requiredKeys) {
        $query = "SELECT COUNT(*) AS CNT FROM TB_Dev_Memory WHERE MEM_KEY='$key' AND DEL_YN='N'"
        $result = & $InspectDBScript exec $query 2>&1 | Out-String
        
        if ($result -match "CNT\s+\|\s+(\d+)") {
            if ([int]$Matches[1] -gt 0) {
                Write-Success "필수 키 존재: $key"
            } else {
                Write-Fail "필수 키 누락: $key"
                $missingKeys += $key
            }
        }
    }
    
    if ($missingKeys.Count -eq 0) {
        $script:ValidationResults.Passed += "TB_Dev_Memory Structure"
        return $true
    } else {
        $script:ValidationResults.Failed += "TB_Dev_Memory Structure"
        return $false
    }
}

function Test-TableSchemaIntegrity {
    Write-Section "3. 핵심 테이블 스키마 무결성 검증"
    
    $coreTables = @('TB_Stock_Master', 'TB_Stock_Price_Day', 'TB_COLLECT_REQ', 'TB_Dev_Memory')
    $allTablesExist = $true
    
    foreach ($table in $coreTables) {
        $query = "SELECT COUNT(*) AS CNT FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='$table'"
        $result = & $InspectDBScript exec $query 2>&1 | Out-String
        
        if ($result -match "CNT\s+\|\s+1") {
            Write-Success "테이블 존재: $table"
        } else {
            Write-Fail "테이블 누락: $table"
            $allTablesExist = $false
        }
    }
    
    if ($allTablesExist) {
        $script:ValidationResults.Passed += "Core Tables"
        return $true
    } else {
        $script:ValidationResults.Failed += "Core Tables"
        return $false
    }
}

function Test-DataCollectionStatus {
    Write-Section "4. 데이터 수집 현황"
    
    $stockQuery = "SELECT COUNT(*) AS Total FROM TB_Stock_Master WHERE USE_YN='Y'"
    $result = & $InspectDBScript exec $stockQuery 2>&1 | Out-String
    
    if ($result -match "Total\s+\|\s+(\d+)") {
        $total = [int]$Matches[1]
        Write-Info "총 종목 수: $total"
        $script:ValidationResults.Metrics['TotalStocks'] = $total
    }
    
    $collectQuery = "SELECT REQ_STATUS, COUNT(*) AS CNT FROM TB_COLLECT_REQ WHERE DEL_YN='N' GROUP BY REQ_STATUS"
    $collectResult = & $InspectDBScript exec $collectQuery 2>&1 | Out-String
    Write-Host $collectResult
    
    $script:ValidationResults.Passed += "Data Collection Status"
    return $true
}

function Test-ProjectStructure {
    Write-Section "5. 프로젝트 폴더 구조"
    
    $requiredFolders = @("src", "Scripts", "DB_Scripts", "Docs", "Tools")
    $allExist = $true
    
    foreach ($folder in $requiredFolders) {
        $path = Join-Path $ProjectRoot $folder
        if (Test-Path $path) {
            Write-Success "폴더 존재: $folder"
        } else {
            Write-Warn "폴더 누락: $folder"
            $allExist = $false
        }
    }
    
    if ($allExist) {
        $script:ValidationResults.Passed += "Project Structure"
    } else {
        $script:ValidationResults.Warnings += "Missing Folders"
    }
    
    return $true
}

function Get-EnvironmentScore {
    $total = $script:ValidationResults.Passed.Count + $script:ValidationResults.Failed.Count
    if ($total -eq 0) { return 0 }
    return [math]::Round(($script:ValidationResults.Passed.Count / $total) * 100, 1)
}

function Write-FinalReport {
    Write-Section "📊 검증 결과 요약"
    
    $score = Get-EnvironmentScore
    $color = if ($score -ge 90) { "Green" } elseif ($score -ge 70) { "Yellow" } else { "Red" }
    
    Write-Host "`n환경 신뢰성 점수: " -NoNewline
    Write-Host "$score%" -ForegroundColor $color
    
    Write-Host "`n통과: $($script:ValidationResults.Passed.Count)개" -ForegroundColor Green
    foreach ($item in $script:ValidationResults.Passed) {
        Write-Host "  ✅ $item" -ForegroundColor Green
    }
    
    if ($script:ValidationResults.Failed.Count -gt 0) {
        Write-Host "`n실패: $($script:ValidationResults.Failed.Count)개" -ForegroundColor Red
        foreach ($item in $script:ValidationResults.Failed) {
            Write-Host "  ❌ $item" -ForegroundColor Red
        }
    }
    
    if ($script:ValidationResults.Warnings.Count -gt 0) {
        Write-Host "`n경고: $($script:ValidationResults.Warnings.Count)개" -ForegroundColor Yellow
        foreach ($item in $script:ValidationResults.Warnings) {
            Write-Host "  ⚠️  $item" -ForegroundColor Yellow
        }
    }
    
    # 리포트 저장
    $reportDir = Join-Path $ProjectRoot "Docs\ValidationReports"
    if (-not (Test-Path $reportDir)) {
        New-Item -Path $reportDir -ItemType Directory -Force | Out-Null
    }
    
    $reportPath = Join-Path $reportDir "Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').json"
    $script:ValidationResults | ConvertTo-Json -Depth 5 | Out-File $reportPath -Encoding UTF8
    Write-Host "`n📄 리포트 저장: Docs\ValidationReports\$(Split-Path $reportPath -Leaf)" -ForegroundColor Cyan
}

# 메인 실행
Write-Host @"

╔═══════════════════════════════════════════════════════════╗
║   Stock_AI_Partner 개발환경 검증                          ║
║   목표: 5년 1000억원                                      ║
╚═══════════════════════════════════════════════════════════╝

"@ -ForegroundColor Cyan

$startTime = Get-Date

Test-ProjectStructure
Test-DatabaseConnection
Test-DevMemoryStructure
Test-TableSchemaIntegrity
Test-DataCollectionStatus

$duration = (Get-Date) - $startTime
Write-FinalReport

Write-Host "`n⏱️  소요 시간: $($duration.TotalSeconds.ToString('F2'))초`n" -ForegroundColor Gray
