# Scripts

유틸리티 스크립트

---

## 📋 파일 목록

### Inspect-DB.ps1 (필수)
데이터베이스 조회 유틸리티

**기능**:
- 테이블 스키마 조회
- 데이터 조회
- 프로시저 정의 확인
- SQL 실행

**사용법**:
```powershell
# 테이블 스키마
.\Scripts\Inspect-DB.ps1 schema TB_TableName

# 데이터 조회
.\Scripts\Inspect-DB.ps1 data TB_TableName 10

# SQL 실행
.\Scripts\Inspect-DB.ps1 exec "SELECT * FROM TB_TableName"
```

---

**작성일**: 2025-12-31
