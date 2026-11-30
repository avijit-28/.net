# VaultPulse WebForms — Project Plan & Architecture

> **Project Path:** `D:\avi\C#\Assignments\Webforms_Assignment1\`  
> **SQL Script:** `D:\avi\C#\Assignments\VaultPulseWebForms\VaultPulse_Schema_and_SPs.sql`  
> **Tech Stack:** ASP.NET Web Forms (.NET Framework), Pure ADO.NET (3-Tier Architecture), MS SQL Server (`VaultPulseDB`), Bootstrap + Custom Fintech CSS (`Plus Jakarta Sans` & `JetBrains Mono`)  
> **Local URL:** `http://localhost:8088/`

---

## 1. Project Overview

**VaultPulse WebForms** is a Core Banking Teller Console and Supervisor Audit Ledger built using **ASP.NET Web Forms** with a strict **3-Tier Architecture** (`Presentation -> BLL -> DAL -> SQL Server`). It supports atomic deposits, withdrawals, and intra-bank transfers with concurrency-safe SQL Server stored procedures, zero-flicker AJAX `UpdatePanel` synchronization, inline supervisor review/reversal, and audit immutability protection.

---

## 2. Master Phase-by-Phase Plan (100-Mark Lab Roadmap)

| Phase | Section & Deliverables | Marks | Status |
|:---:|---|:---:|:---:|
| **Phase 1** | **MS SQL Server Database, Normalized Schema & 6 Stored Procedures** | **25** | ✅ Completed |
| **Phase 2** | **3-Tier Architecture & Parameterized Pure ADO.NET (Models / DAL / BLL)** | **25** | ✅ Completed |
| **Phase 3** | **ASP.NET Web Forms UI, 3 Conditional UpdatePanels & Validators** | **15** | ✅ Completed |
| **Phase 4** | **GridView Ledger Operations, Paging, Sorting & Inline Supervisor Review** | **20** | ✅ Completed |
| **Phase 5** | **Fintech UI Modernization, Edge-Case Verification & Viva Prep** | **15** | ✅ Completed |

---

## 3. Phase Breakdown & Implementation Details

### Phase 1: Database Design & Stored Procedures (`VaultPulseDB`)

#### Normalized Tables (3 Tables)
1. **`dbo.Customers`**
   - `CustomerId` (PK), `FullName`, `PANNumber` (`UNIQUE`), `MobileNo`, `KYCStatus`, `CreatedAt`
2. **`dbo.Accounts`**
   - `AccountId` (PK), `AccountNumber` (`UNIQUE`), `CustomerId` (FK -> `Customers`), `AccountType` (`CHECK`: `'Savings' | 'Current'`), `Balance`, `DailyWithdrawalLimit`, `AccountStatus` (`CHECK`: `'Active' | 'Frozen' | 'Closed'`)
3. **`dbo.Transactions`**
   - `TxnId` (PK), `ReferenceNo` (`UNIQUE`, format `TXN-YYYYMMDD-HHMMSS-XXXX`), `AccountId` (FK -> `Accounts`), `TargetAccountId` (Nullable FK -> `Accounts`), `TxnType` (`CHECK`: `'Deposit' | 'Withdrawal' | 'Transfer'`), `Amount`, `ClosingBalance`, `TxnDate`, `ApprovalStatus` (`CHECK`: `'Posted' | 'Flagged' | 'Reversed'`), `Remarks`

#### Stored Procedures (5 Mandatory + 1 Helper = 6 Total)
1. **`dbo.usp_ProcessTransaction`** *(Core ACID Banking Engine)*
   - Uses `BEGIN TRANSACTION`, `COMMIT`, `ROLLBACK` (`SET XACT_ABORT ON`) and `WITH (UPDLOCK, HOLDLOCK)` row locking to prevent race conditions and double-spending.
   - Enforces active account checks, daily withdrawal limits, and minimum balance rules (`₹1,000` for Savings, `₹0` for Current).
   - Performs atomic debit + credit for intra-bank transfers.
   - Automatically marks transactions `> ₹50,000` as **`Flagged`** for supervisor audit; otherwise **`Posted`**.
   - Returns `@ReferenceNo`, `@StatusCode` (`0` = Success, `1` = Business Rule Error), and `@StatusMessage`.
2. **`dbo.usp_GetTransactions`** *(Dynamic Ledger Query)*
   - Filters by `AccountNumber`, `TxnType`, `ApprovalStatus`, `StartDate`, `EndDate`, and `ReferenceNo`.
   - Supports dynamic sorting (`TxnDate`, `Amount`, `ReferenceNo` ASC/DESC).
3. **`dbo.usp_UpdateTransactionReview`** *(Supervisor Inline Audit & Reversal)*
   - Allows supervisors to update `ApprovalStatus` (`Posted`, `Flagged`, `Reversed`) and `Remarks`.
   - **Compensating Balance Restoration:** When marked `Reversed`, automatically reverses the financial effect (deducts Deposit, refunds Withdrawal, or reverses Transfer between Source and Target).
4. **`dbo.usp_DeleteOrVoidTransaction`** *(Audit Immutability Guard)*
   - Blocks deletion of `Posted` records (`"Posted transaction records are immutable and cannot be deleted"`).
   - Permits voiding only unposted/flagged records.
5. **`dbo.usp_GetBranchSummary`** *(Branch KPI Aggregation)*
   - Computes `TotalDeposits`, `TotalWithdrawals`, `FlaggedCount`, and `ActiveAccountsCount`.
6. **`dbo.usp_GetAccountsForTeller`** *(Helper SP)*
   - Loads active accounts, current balances, customer info, and calculated `RemainingDailyLimit` for today.

---

### Phase 2: 3-Tier Architecture & Pure ADO.NET

```
Webforms_Assignment1/
├── Models/
│   └── Account.cs              # Account, BranchSummary, TransactionFilter, TransactionResult
├── DAL/
│   ├── DbHelper.cs             # Reads VaultPulseConnStr from Web.config
│   ├── AccountDAL.cs           # Executes usp_GetAccountsForTeller via SqlDataReader
│   └── TransactionDAL.cs       # Parameterized SqlCommand calls, DBNull handling, using() cleanup
├── BLL/
│   ├── AccountBLL.cs           # Account validation & retrieval
│   └── TransactionBLL.cs       # Server-side business validation (Amount > 0, Self-Transfer check)
└── Web.config                  # VaultPulseConnStr connection string
```

Key ADO.NET practices enforced:
- `CommandType.StoredProcedure` with strongly-typed `SqlParameter` (zero SQL injection).
- Explicit nullable handling: `(object)targetAccountId ?? DBNull.Value`.
- Proper `using` blocks for `SqlConnection`, `SqlCommand`, `SqlDataReader`, and `SqlDataAdapter`.

---

### Phase 3: Presentation UI & Conditional AJAX UpdatePanels

- **3 Isolated `UpdatePanel` Zones (`UpdateMode="Conditional"`):**
  1. **`upSummary`**: 4 Branch KPI Cards (Total Inflow, Total Outflow, Flagged Audit Queue `> ₹50,000`, Active Accounts).
  2. **`upEntry`**: Teller Posting Console with dynamic Account Snapshot Ribbon (Holder, PAN, Type, Balance, Remaining Daily Limit), Segmented Transaction Type toggle (`Deposit | Withdrawal | Transfer`), conditional Target Account dropdown, and `UpdateProgress` backdrop-blur spinner overlay.
  3. **`upGrid`**: Search/Filter bar + `gvTransactions` ledger table.
- **Client & Server Validation (`ValidationGroup="vgEntry"`):**
  - `RequiredFieldValidator` (Source Account, Amount)
  - `RangeValidator` (`₹1` to `₹1,00,00,000`)
  - `CompareValidator` (`Source != Target` when `TxnType == Transfer`)

---

### Phase 4: GridView Ledger Operations

- `DataKeyNames="TxnId,ApprovalStatus"`
- **Paging & Sorting:** `AllowPaging="True"` (`PageSize="8"`), `AllowSorting="True"` backed by `ViewState` sort state.
- **Status Badges:** `Posted` (Emerald), `Flagged` (Amber), `Reversed` (Rose).
- **Inline Editing (`EditItemTemplate`):** `ddlEditStatus` + `txtEditRemarks` for supervisor review.
- **Cross-Panel Sync:** Submitting, updating, or voiding a transaction calls `upSummary.Update()` and `upGrid.Update()` (and `upEntry.Update()` on reversal) so all 3 zones stay synchronized without full-page reload.

---

### Phase 5: Fintech UI Modernization & Verification

- **Design System (`Site.Master`, `Content/Site.css`):**
  - Dark slate enterprise navbar (`#0f172a`) with `VaultPulse.NET` branding, live engine status pill, and teller session badges (`DEL-01`, `TLR-7701`).
  - `Plus Jakarta Sans` UI typography + `JetBrains Mono` with `tabular-nums` for currency alignment.
  - Responsive full-width inputs, card hover lift animations, and clean pill badges.

---

## 4. System Architecture Diagram

```mermaid
flowchart TB
    subgraph Client["Browser (Default.aspx & Site.Master)"]
        SM["ScriptManager (AJAX)"]
        Z1["Zone 1: upSummary (KPI Cards)"]
        Z2["Zone 2: upEntry (Teller Form + Validators)"]
        Z3["Zone 3: upGrid (Filters + gvTransactions)"]
    end

    subgraph CodeBehind["Default.aspx.cs"]
        EV["Event Handlers & Cross-Panel Sync"]
    end

    subgraph BLL["BLL/"]
        ABLL["AccountBLL.cs"]
        TBLL["TransactionBLL.cs"]
    end

    subgraph DAL["DAL/ (Pure ADO.NET)"]
        DBH["DbHelper.cs"]
        ADAL["AccountDAL.cs"]
        TDAL["TransactionDAL.cs"]
    end

    subgraph DB["MS SQL Server (VaultPulseDB)"]
        SP["6 Stored Procedures (ACID + UPDLOCK/HOLDLOCK)"]
        TBL["Customers -> Accounts -> Transactions"]
    end

    Client <-->|"Partial AJAX Postback"| CodeBehind
    EV --> ABLL & TBLL
    ABLL --> ADAL
    TBLL --> TDAL
    ADAL & TDAL --> DBH
    ADAL & TDAL -->|"CommandType.StoredProcedure"| SP
    SP --> TBL
```

---

## 5. Verification & Edge-Case Test Checklist

| # | Test Scenario | Expected Outcome |
|---|---|---|
| 1 | **Normal Deposit** | Balance increases; `Posted` badge; KPI Inflow updates; no page reload |
| 2 | **Self-Transfer Attempt** | `CompareValidator` blocks submission immediately on client |
| 3 | **Savings Min Balance / Overdraft** | SP rolls back (`StatusCode = 1`); red alert displays min `₹1,000` rule |
| 4 | **High-Value Transaction (`> ₹50,000`)** | Saved with `Flagged` (Amber) badge; `Flagged Review Queue` KPI increments |
| 5 | **Posted Delete Guard & Reversal** | Clicking `Void` on `Posted` row is blocked; `Review -> Reversed` restores balance |

---

## 6. How to Run Locally

1. Ensure SQL Server is running and execute `D:\avi\C#\Assignments\VaultPulseWebForms\VaultPulse_Schema_and_SPs.sql` to initialize `VaultPulseDB`.
2. Verify `VaultPulseConnStr` in `D:\avi\C#\Assignments\Webforms_Assignment1\Web.config`.
3. Launch via Visual Studio (`Webforms_Assignment1.slnx` -> `F5`) or IIS Express:
   ```powershell
   & "C:\Program Files\IIS Express\iisexpress.exe" /path:"D:\avi\C#\Assignments\Webforms_Assignment1" /port:8088
   ```
4. Open `http://localhost:8088/` in your browser.
