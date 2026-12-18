# AR Current Status Dashboard — Design Document

**Source report:** `/CCEJ/RDFIARR_AR_CURRENT_STATS` — "Report Program for AR current status list" (Gap 3890, DSD open-item list)
**Transaction code:** *[T-CODE — not present in the supplied files; fill in]*
**Reference dashboard:** Delivery Schedule Check (pattern taken from *RAP Analytical Dashboard — Sample & Step-by-Step Guide*)
**Target:** S/4HANA 2025 (clean-core, ABAP CDS view entities + RAP, OData V4, SAPUI5 Overview Page); portable to SAP BTP
**Status:** design + code complete, **nothing activated or executed** — see §15 for what must be verified first

---

## 1. Scope and restrictions

| Item | Handling |
|---|---|
| Q4R | Not accessed. The report was analysed from the four source includes in `AR Current Stats/`. The Delivery Schedule Check dashboard was taken from the reference guide only (its text, code samples and pitfalls); its actual screens in Q4R were **not** inspected, so look-and-feel details beyond the guide must be compared by someone with Q4R access. |
| Changes in SAP | None. No object was created, activated or modified in any system. All code is in `Dashboard/`. |
| Existing report | Untouched. It stays the reference for the reconciliation run (§14). |
| Business logic | Preserved rule by rule (§6); every intended difference is listed in §15.2. |

## 2. Analysis of the existing report

### 2.1 Purpose
Lists all **open customer items (BSID)** with delivery, tour (driver/route), plant, sales-office, invoicing-method, billing-responsible and collection-specialist information, for DSD (direct store delivery) collections follow-up. Output is a classic ALV grid (41 columns), sorted by delivery plant and ship-to.

### 2.2 Selection screen

| Screen field | Type | Mandatory | Used for |
|---|---|---|---|
| `S_BUKRS` Company code | select-option | yes | BSID filter; authority check `F_BKPF_BUK` ACTVT 03 per company code |
| `S_PAYER` Payer | select-option | yes | BSID-KUNNR; validated against KNA1 |
| `S_BILLTO` Bill-to | select-option | no | BSID-XREF1; validated against KNA1 |
| `S_DELPLT` Delivery plant | select-option | no | post-filter on derived delivery plant; validated against `/CCEJ/TZKTFI0001` |
| `S_BLART` Document type | select-option | no | BSID-BLART |
| `S_BUDAT` Posting date | select-option | yes | BSID-BUDAT |
| `S_DUEDAT` Payment due date | select-option | no | post-filter on calculated due date |
| `S_BILPLT` Billing plant | select-option | no | KNVV filter + post-filter on bill-to billing plant; validated |
| `S_VRSDG` Delivery slip attach category | select-option | no | KNB1-VRSDG filter; validated against T053V |
| `S_OSFLAG` Online settlement flag | single value (MOD-005) | no | switches the store-scope logic (§6, rule R9) |

### 2.3 Data sources

| Table | Used for |
|---|---|
| BSID | open customer items (main read) |
| KNA1, KNVV, KNB1 | names, sales-area data (plants, sales office, group 2, billing responsible), payment-advice rule / slip category |
| VBRK, VBRP, LIKP | invoice → delivery date; invoice → sales order |
| VBAK, VBKD | visit-list number (tour key); your-reference (sales office + route) |
| `/DSD/HH_RAHD` | tour header: driver, co-driver, plant |
| T053B, T053W, TVV2T, TVKBT | texts: sending method, slip attach, invoice format, sales office |
| `/CCEJ/TZKTFI0001`, `/CCEJ/TZKTSD0004`, `/CCEJ/TZKTSD0005` | plant abbreviations, sales route, online-settlement store flag |
| PA0002 | billing-responsible name |
| UDMBPSEGMENTS + `BAPI_USER_GET_DETAIL` | collection specialist + display name |
| TVARVC `/CCBJI/RTR_KTOKD_ONLINEFLAG` | account groups in scope for the online-settlement rule |
| `DETERMINE_DUE_DATE` | payment due date |

### 2.4 Processing flow
`INITIALIZATION` clear → `AT SELECTION-SCREEN` (auth check, validations) → `F_GET_DATA` (BSID + all lookups) → `F_PROCESS_DATA` (one output row per BSID row, post-filters) → `F_PREPARE_FCAT` / `F_CALL_ALV`.

### 2.5 Change history carried into the design
MOD-001 sales office/name/route/GL account · MOD-002 sold-to + route/driver for XC/XV · MOD-003 reference from VBKD instead of VBAK · MOD-004 GL account without conversion exit · MOD-005 online-settlement flag · MOD-006…011 performance/ATC edits of 2026 (table types reverted, F_GET_RAHD guard, TZKTSD0005 company filter, VBKD header map, BAPI user cache, AMDP idea). **MOD-006…011 are superseded**: they work around the ABAP-side row-by-row processing that the CDS push-down removes.

## 3. Solution architecture

```
 SAPUI5 Overview Page "AR Current Status"   (04_ui_app)          SAPUI5 Fiori elements List Report (05_ui_list_report)
   8 analytical cards + chart/table switch + line-item dialog      full 41-column list, export, object page
        │  OData V4 – UI  /CCBJI/UI_ARCS_ANA_O4                                 │  OData V4 – UI  /CCBJI/UI_ARCS_LIST_O4
        ▼                                                                 ▼
 /CCBJI/UI_ARCS_ANALYTICS (service definition)                         /CCBJI/UI_ARCS_LIST (service definition)
        │ expose                                                          │ expose
 /CCBJI/I_ARCS_OpenItemCube  (#CUBE, measures, mandatory filters)      /CCBJI/C_ARCS_OpenItem  (RAP projection, transactional_query + metadata extension)
        └─────────────────────────────┬───────────────────────────────────┘
                              /CCBJI/I_ARCS_OpenItem   (root view entity = one classic ALV row)
                                      │  texts: names, plant names, sales-office text, user, employee
                              /CCBJI/I_ARCS_OpenItemMaster  (L3: master-data codes, delivery plant, office/route, scope flags)
                                      │
                              /CCBJI/I_ARCS_OpenItemSales   (L2: invoice → sales order → your-reference / tour key)
                                      │
                              /CCBJI/I_ARCS_OpenItemKeys    (L1: open items with SA netting) ◄─ /CCBJI/I_ARCS_SaNet, /CCBJI/I_ARCS_DocKey
                                      │
                              /CCBJI/I_ARCS_OpenItemRaw     ◄─ I_OperationalAcctgDocItem (released)  [replaces BSID]
                                      │
              /CCBJI/I_ARCS_W_*  wrapper views (10, aggregating) + direct joins of 1:1 tables (T053B/W, TVV2T, TVKBT, KNB1, VBRK, LIKP, VBAK)
```

**Why layers:** a view-entity join condition can only compare elements, not computed expressions, so each derived key (tour key, delivery plant, sales office) needs its own layer before it can drive the next join. The layers are also the reconciliation checkpoints.

**Clean-core:** the base reads the released `I_OperationalAcctgDocItem`, `I_Customer`, `I_CalendarDate`, `I_User`. Everything with no released equivalent is either isolated in a `/CCBJI/I_ARCS_W_*` wrapper (KNVV extension fields, `/CCEJ/*`, `/DSD/*`, PA0002, TVARVC, UDMBPSEGMENTS, VBRP, VBKD — these need `max()`/`group by` to avoid duplicate rows and double-counted amounts) or joined directly where the join is 1:1 (T053B/W, TVV2T, TVKBT, KNB1, VBRK, LIKP, VBAK). **Trade-off of the smaller view count:** the directly joined tables sit in L2/L3/L4 instead of one wrapper each, so replacing them later touches those views rather than one file. Total: 19 CDS views (was 29).

**RAP:** the report is read-only, so the RAP business object is a *query* BO: root view entity + projection with `provider contract transactional_query` + metadata extension + service definition/binding. No behavior definition is needed (add one only if actions such as "send reminder" are ever required).

## 4. Dashboard design

### 4.1 Layout (follows the Delivery Schedule Check pattern: global filter bar + analytical cards)

```
┌──────────────────────────────────────────────────────────────────────────────────────────────┐
│ AR Current Status                                                                            │
│ Company Code* ▾  Posting Date* ▾  Payer ▾  Bill-To ▾  Delivery Plant ▾  Billing Plant ▾       │
│ Document Type ▾  Due Date ▾  Delivery Slip Category ▾  Online Settlement Store ▾  Standard Scope ▾   [Go] │
├──────────────────────┬──────────────────────┬──────────────────────┬─────────────────────────┤
│ 1 Open Receivables   │ 2 Aging              │ 3 By Delivery Plant  │ 4 By Collection         │
│   ¥ 123,456,789      │   ¥ 123,456,789      │   Overdue ¥ 45,000,000 │   Specialist           │
│   Donut: overdue /   │   Column: Not due,   │   Stacked column:     │   Overdue ¥ 45,000,000  │
│   not due            │   1-30,31-60,61-90,90+│  overdue + not due   │   Stacked bar            │
│   [▮ chart|▤ table][☰]│   [▮|▤][☰]          │   [▮|▤][☰]            │   [▮|▤][☰]              │
├──────────────────────┼──────────────────────┼──────────────────────┼─────────────────────────┤
│ 5 By Sales Office    │ 6 By Payment Method  │ 7 Items by Doc Type  │ 8 Open Amount by        │
│   Bar                │   Donut              │   1,234 items        │   Posting Month (line)  │
│   [▮|▤][☰]           │   [▮|▤][☰]           │   Column             │   [▮|▤][☰]              │
└──────────────────────┴──────────────────────┴──────────────────────┴─────────────────────────┘
 * mandatory.  Click a bar / slice / stack  →  dialog "Line items" (current filters + clicked value)
 Dialog: 13 key columns · "Export to Excel" (all 41 report columns) · Close
```

Defaults on opening: Posting Date = current month, **Standard Scope = X** (equals the classic default of an empty online-settlement flag), then search runs once.

### 4.2 Cards

| # | Card (id) | Chart | Dimension | Measures | Header number (and why it is valid) |
|---|---|---|---|---|---|
| 1 | Open Receivables (`arcs_total`) | Donut | Due Status | Open Amount | Open Amount = total of the donut |
| 2 | Aging (`arcs_aging`) | Column | Aging bucket | Open Amount | Open Amount = total of the columns |
| 3 | By Delivery Plant (`arcs_plant`) | Stacked column | Delivery Plant | Overdue, Not Due | Overdue Amount = one stack of every column |
| 4 | By Collection Specialist (`arcs_collector`) | Stacked bar | Collection Specialist | Overdue, Not Due | Overdue Amount = one stack |
| 5 | By Sales Office (`arcs_office`) | Bar | Sales Office | Open Amount | Open Amount |
| 6 | By Payment Method (`arcs_paymethod`) | Donut | Payment Method | Open Amount | Open Amount |
| 7 | Items by Document Type (`arcs_doctype`) | Column | Document Type | Item Count | Item Count |
| 8 | Open Amount by Posting Month (`arcs_trend`) | Line | Posting year-month | Open Amount | Open Amount |

Every card is sorted by its **dimension**, never by a measure (a measure sort makes OVP reject the card — pitfall from the guide). Ranking "top payers" is therefore done in the line-item dialog, not on a card.

### 4.3 Interaction and navigation
- **Chart ⇄ table** switch on each card (table = the chart's own data, one row per dimension value, one column per measure, plus total).
- **☰ button** and **click on a bar/slice/stack** open the *Line items* dialog: current filter bar values + the clicked dimension (+ DueStatus when an Overdue/Not-due stack was clicked). Up to 5 000 rows; message if truncated.
- **Export to Excel** from the dialog: all 41 columns of the classic ALV in the same order.
- **Cross-app navigation:** the list report (`ARCurrentStatsList-display`) is the full, classic-equivalent list with the same filters, variants, export and an object page per item; the dashboard dialog is the quick view.

## 5. KPI definitions

All amounts are in transaction (document) currency, as in the classic report. The cube shows currency as a dimension; **do not add amounts across currencies** (single-currency JPY for CCEJ).

| KPI | Definition |
|---|---|
| **Open Amount** | Σ signed item amount (+ netted SA items). Debit (S) positive, credit (H) negative — classic `WRBTR × (−1 if SHKZG = H)` |
| **Overdue Amount** | Open Amount of items with **Net Due Date < today** (due today = not due) |
| **Not Due Amount** | Open Amount of items with Net Due Date ≥ today |
| **Invoices / Debits**, **Credits / Payments** | Open Amount split by debit/credit indicator |
| **Overdue 1-30 / 31-60 / 61-90 / > 90 days** | Open Amount by days past Net Due Date (bucket boundaries: ≤30, ≤60, ≤90, > 90) |
| **Open Items / Overdue Items / Not Due Items** | counts of report rows |
| **Days Past Due** | `today − Net Due Date` (negative = days until due) |
| Aging bucket codes | `00` Not due · `01` 1-30 · `02` 31-60 · `03` 61-90 · `04` > 90 |

*Overdue/aging KPIs are additions for the dashboard; they use only report fields (due date, amount). The classic report has no aging.*

## 6. Business rules and their implementation

| # | Classic rule (form) | Implementation |
|---|---|---|
| R1 | Open customer items = BSID | `/CCBJI/I_ARCS_OpenItemRaw`: `FinancialAccountType = 'D'`, `ClearingAccountingDocument = ''` on `I_OperationalAcctgDocItem` |
| R2 | Credit items negative (`SHKZG = H`) | `SignedAmount = abs(amount) × −1` for `H` |
| R3 | Amount shown ×100 (JPY internal format) | not needed: currency semantics (`curr_to_decfloat_amount`) give the real amount |
| R4 | SA items whose XBLNR = an invoice number are added to that invoice's amount and not listed separately (`F_POPULATE_FINAL`, range `G_R_RANGE`) | `/CCBJI/I_ARCS_SaNet` (Σ per company/customer/invoice) joined in L1; SA row hidden when `/CCBJI/I_ARCS_DocKey` finds the invoice |
| R5 | Payment due date by `DETERMINE_DUE_DATE` | `NetDueDate` of the released view (see §15.2 D3) |
| R6 | Tour documents XE/ZX/ZY: tour = `'20' && XBLNR` → driver/route/plant from `/DSD/HH_RAHD` | `Raw.IsTourDocument`, `Sales.TourKey`, `W_Tour`; delivery plant = tour plant |
| R7 | Other documents: RV/RW → own invoice; SA/XC/XV → invoice in XBLNR+0(10); invoice → VBRP → sales order → VBAK-XBLNR (visit list) → tour `'20' && visit list` | `Raw.TourBillingDocument`, `W_BillingItem`, VBAK, `Sales.TourKey` |
| R8 | `DRIVER_CD = RAHD-CODRIVER`, `ROUTE_CD = RAHD-DRIVER` (sic) | kept identical (`DriverCode = CoDriver`, `RouteCode = Driver`) so figures match; names from KNA1 |
| R9 | Online settlement (MOD-005): flag `X` → keep payers registered in `/CCEJ/TZKTSD0005` with flag X; flag blank → drop payers whose account group is in TVARVC but that are **not** registered with blank flag | two row flags in L3: `IsOnlineSettlement` (= registered with X) and `IsStandardScope` (= not dropped by the blank rule). Filter bar: *Online Settlement Store = X* reproduces flag X; *Standard Scope = X* (default) reproduces the blank flag |
| R10 | Delivery plant: tour plant (tour docs) → else KNVV plant of ship-to → else of payer | `Master.DeliveryPlant` |
| R11 | Sales plant, billing plant, billing responsible, invoice-format group from **bill-to** KNVV; sending method / slip attach from **bill-to** KNB1 | `BillKnvv` (wrapper), `BillCo` (KNB1) joins |
| R12 | Sales office + route: from VBKD-IHREZ (`+0(4)`, `+4(4)`) of the invoice's sales order — own invoice first, no fallback if the invoice exists but VBKD is empty; else invoice in XBLNR+0(10); if still empty: KNVV office of payer and route from `/CCEJ/TZKTSD0004` | `Sales.SalesRefText`, `Master.SalesOffice/SalesRoute` |
| R13 | Delivery date = LIKP-LFDAT of VBRK-XBLNR | VBRK → LIKP |
| R14 | Invoice format = `KVGR2:TVV2T-BEZEI` | `L4.InvoiceFormat` |
| R15 | Rep name = `PA0002-LNAMK FNAMK`; collection specialist name = last name first name | `W_EmployeeName`, `I_User` |
| R16 | Post-filters: delivery plant, due date, slip category, billing plant | cube/list filter-bar fields `DeliveryPlant`, `NetDueDate`, `DeliverySlipCategory`, `BillingPlant` (same semantic: blank value is excluded once the filter is set) |
| R18 | Selection validations (messages 127/128/115/134/120) | replaced by value helps and standard "no data" state |
| R19 | GL account shown without conversion exit (MOD-004) | plain `GLAccount` element, no conversion |
| R20 | Sorted by delivery plant, ship-to | default sort of the list report |

## 7. Filters and selection criteria

| Classic parameter | Dashboard / list filter | Cube element | Mandatory |
|---|---|---|---|
| `S_BUKRS` | Company Code | `CompanyCode` (key) | **yes** (`@Consumption.filter.mandatory`) |
| `S_BUDAT` | Posting Date | `PostingDate` | **yes** (interval) |
| `S_PAYER` | Payer | `Payer` | **no** — see decision O1 |
| `S_BILLTO` | Bill-To | `BillToCustomer` | no |
| `S_DELPLT` | Delivery Plant | `DeliveryPlant` | no |
| `S_BLART` | Document Type | `DocumentType` | no |
| `S_DUEDAT` | Due Date | `NetDueDate` | no |
| `S_BILPLT` | Billing Plant | `BillingPlant` | no |
| `S_VRSDG` | Delivery Slip Category | `DeliverySlipCategory` | no |
| `S_OSFLAG` | Online Settlement Store / Standard Scope | `IsOnlineSettlement`, `IsStandardScope` | no (default Standard Scope = X) |
| — (new) | Sales office, collection specialist, payment method, aging … | respective elements | no |

## 8. CDS objects

| Object | Type | Purpose | Reads |
|---|---|---|---|
| `/CCBJI/I_ARCS_W_CustSales` | wrapper | one row per customer from KNVV (`max()` per attribute) | `knvv` |
| `/CCBJI/I_ARCS_W_SiteName` | wrapper | plant abbreviation | `/ccej/tzktfi0001` |
| `/CCBJI/I_ARCS_W_SalesRoute` | wrapper | sales route per customer | `/ccej/tzktsd0004` |
| `/CCBJI/I_ARCS_W_Tour` | wrapper | tour header | `/dsd/hh_rahd` |
| `/CCBJI/I_ARCS_W_BillingItem`, `_SalesRef` | wrapper | invoice → sales order, order → your-reference | `vbrp`, `vbkd` |
| `/CCBJI/I_ARCS_W_OnlineAcctGrp` | wrapper | account groups in scope | `tvarvc` |
| `/CCBJI/I_ARCS_W_StoreFlag` | wrapper | online-settlement flag per store | `/ccej/tzktsd0005` |
| `/CCBJI/I_ARCS_W_EmployeeName` | wrapper | current employee name | `pa0002` |
| `/CCBJI/I_ARCS_W_CollSpec` | wrapper | collection specialist per BP | `udmbpsegments` |
| `/CCBJI/I_ARCS_OpenItemRaw` | basic | open customer items, signed amount, helper keys | `I_OperationalAcctgDocItem` |
| `/CCBJI/I_ARCS_SaNet`, `/CCBJI/I_ARCS_DocKey` | helper | SA netting / existence | Raw |
| `/CCBJI/I_ARCS_OpenItemKeys` (L1), `_Sales` (L2), `_Master` (L3) | composite | derivation layers | see §3 |
| `/CCBJI/I_ARCS_OpenItem` (L4) | root view entity | classic ALV row + aging helpers | L3 + texts |
| `/CCBJI/I_ARCS_OpenItemCube` | #CUBE | dimensions, measures, mandatory filters | `/CCBJI/I_ARCS_OpenItem`, `I_CalendarDate` |
| `/CCBJI/C_ARCS_OpenItem` + metadata extension | projection | list report: 41 line-item columns, selection fields, 5 facets | `/CCBJI/I_ARCS_OpenItem` |
| `/CCBJI/UI_ARCS_ANALYTICS` / `/CCBJI/UI_ARCS_LIST` | service definitions | `ArCurrentStatsAnalytics` / `ArCurrentStats` | |
| `/CCBJI/UI_ARCS_ANA_O4` / `/CCBJI/UI_ARCS_LIST_O4` | service bindings (OData V4 – UI) | created in ADT | |
| `/CCBJI/CL_ARCS_RECON` | class | reconciliation (§14) | classic report + L4 |

## 9. Field mapping (classic ALV column → CDS element)

Order = ALV field catalog (`F_PREPARE_FCAT`). Column labels in the classic report come from text symbols that were not part of the files; the labels below are derived from the code comments — align them with the real text symbols in translation (i18n).

| # | ALV column (classic) | CDS element | Label | Classic source / logic | CDS source |
|---|---|---|---|---|---|
| 1 | `BUKRS` | `CompanyCode` | Company Code | BSID-BUKRS | I_OperationalAcctgDocItem.CompanyCode |
| 2 | `DELV_PLANT` | `DeliveryPlant` | Delivery Plant | RAHD-PLANT (tour docs XE/ZX/ZY) else KNVV-VWERK of ship-to, else of payer | W_Tour.Plant / W_CustSales.DeliveringPlant |
| 3 | `DELV_PLANT_NAME` | `DeliveryPlantName` | Delivery Plant Name | /CCEJ/TZKTFI0001-ZKZPLTNAMEA (BUKRS + plant) | W_SiteName |
| 4 | `PAYER` | `Payer` | Payer | BSID-KUNNR | I_OperationalAcctgDocItem.Customer |
| 5 | `PAYER_NAME` | `PayerName` | Payer Name | KNA1-NAME1 | I_Customer.CustomerName |
| 6 | `BILL_TO` | `BillToCustomer` | Bill-To | BSID-XREF1 | Reference1IDByBusinessPartner (first 10) |
| 7 | `BILL_TO_NAME` | `BillToName` | Bill-To Name | KNA1-NAME1 | I_Customer.CustomerName |
| 8 | `SOLD_TO` | `SoldToCustomer` | Sold-To | BSID-XREF2 | Reference2IDByBusinessPartner (first 10) |
| 9 | `SOLD_NM` | `SoldToName` | Sold-To Name | KNA1-NAME1 of XREF2+0(10) | I_Customer.CustomerName |
| 10 | `DELV_DATE` | `DeliveryDate` | Delivery Date | LIKP-LFDAT via VBRK-XBLNR of the invoice | VBRK + LIKP |
| 11 | `SHIP_TO` | `ShipToCustomer` | Ship-To | BSID-XREF3 | Reference3IDByBusinessPartner (first 10) |
| 12 | `SHIP_TO_NAME` | `ShipToName` | Ship-To Name | KNA1-NAME1 | I_Customer.CustomerName |
| 13 | `DRIVER_CD` | `DriverCode` | Driver Code | /DSD/HH_RAHD-CODRIVER (sic - classic maps CODRIVER to DRIVER_CD) | W_Tour.CoDriver |
| 14 | `DRIVER_NM` | `DriverName` | Driver Name | KNA1-NAME1 of driver code | I_Customer.CustomerName |
| 15 | `ROUTE_CD` | `RouteCode` | Route Code | /DSD/HH_RAHD-DRIVER (sic - classic maps DRIVER to ROUTE_CD) | W_Tour.Driver |
| 16 | `ROUTE_NM` | `RouteName` | Route Name | KNA1-NAME1 of route code | I_Customer.CustomerName |
| 17 | `BELNR` | `AccountingDocument` | Invoice / Document No. | BSID-BELNR | key |
| 18 | `DOC_TYPE` | `DocumentType` | Document Type | BSID-BLART | AccountingDocumentType |
| 19 | `POS_DATE` | `PostingDate` | Posting Date | BSID-BUDAT | PostingDate |
| 20 | `CUTOFF_DATE` | `CutoffDate` | Cut-off (Baseline) Date | BSID-ZFBDT | BaselineDueDate |
| 21 | `DUE_DATE` | `NetDueDate` | Payment Due Date | DETERMINE_DUE_DATE( faede ) -> NETDT | NetDueDate (see reconciliation note) |
| 22 | `DOC_DATE` | `DocumentDate` | Document Date | BSID-BLDAT | DocumentDate |
| 23 | `AMT_TOTAL` | `OpenAmount` | Amount | BSID-WRBTR x(-1 if SHKZG=H) + netted SA items, x100 for JPY display | SignedAmount + W_SaNet; currency semantics replace x100 |
| 24 | `INV_SEND` | `InvoiceSendingMethod` | Invoice Sending Method | T053B-TXT20 via KNB1-SREGL (bill-to, company code) | KNB1 + T053B |
| 25 | `INV_FORMAT` | `InvoiceFormat` | Invoice Format | KNVV-KVGR2 && ':' && TVV2T-BEZEI (bill-to) | W_CustSales + TVV2T |
| 26 | `DELV_SLIP` | `DeliverySlipAttach` | Delivery Slip Attach | T053W-VRSTX via KNB1-VRSDG (bill-to) | KNB1 + T053W |
| 27 | `SALES_PLT_CODE` | `SalesPlant` | Sales (Negotiation) Plant | KNVV-/CCEJ/KNVV_ZKZNEGWERKS (bill-to) | W_CustSales.SalesPlant |
| 28 | `SALES_PLT_NAME` | `SalesPlantName` | Sales Plant Name | /CCEJ/TZKTFI0001-ZKZPLTNAMEA | W_SiteName |
| 29 | `BILL_PLNT` | `BillingPlant` | Billing Plant | KNVV-/CCEJ/KNVV_ZKZBLGWERKS (bill-to) | W_CustSales.BillingPlant |
| 30 | `BILL_PLT_NAM` | `BillingPlantName` | Billing Plant Name | /CCEJ/TZKTFI0001-ZKZPLTNAMEA | W_SiteName |
| 31 | `REP_EMP_CODE` | `RepEmployee` | Billing Responsible (Sales Rep) | KNVV-/CCEJ/KNVV_ZKZBLLOPRCD (bill-to) | W_CustSales.BillingResponsible |
| 32 | `REP_EMP_NAME` | `RepEmployeeName` | Billing Responsible Name | PA0002-LNAMK && ' ' && FNAMK | W_EmployeeName |
| 33 | `COLL_PAYER` | `CollectionSpecialist` | Collection Specialist | UDMBPSEGMENTS-COLL_SPECIALIST (payer) | W_CollSpecialist |
| 34 | `COLL_PAYER_NAME` | `CollectionSpecialistName` | Collection Specialist Name | BAPI_USER_GET_DETAIL last name && first name | I_User.UserDescription |
| 35 | `PAY_MTHD` | `PaymentMethod` | Payment Method | BSID-ZLSCH | PaymentMethod |
| 36 | `XBLNR` | `ReferenceDocument` | Reference | BSID-XBLNR | DocumentReferenceID |
| 37 | `TEXT` | `ItemText` | Item Text | BSID-SGTXT | DocumentItemText |
| 38 | `VKBUR` | `SalesOffice` | Sales Office | VBKD-IHREZ+0(4) of the sales order, else KNVV-VKBUR of payer | W_SalesRef / W_CustSales |
| 39 | `BEZEI` | `SalesOfficeName` | Sales Office Name | TVKBT-BEZEI | TVKBT |
| 40 | `ZKZPDCROUTE` | `SalesRoute` | Sales Route | VBKD-IHREZ+4(4), else /CCEJ/TZKTSD0004-ZKZPDCROUTE | W_SalesRef / W_SalesRoute |
| 41 | `SAKNR` | `GLAccount` | GL Account | BSID-SAKNR (no conversion exit - MOD-004) | GLAccount |


Cube-only additions: `FiscalYear`, `AccountingDocumentItem` (keys), `DebitCreditCode`, `TransactionCurrency`, `DeliverySlipCategory`, `IsOnlineSettlement`, `IsStandardScope`, `DueStatus`, `AgingBucket`, `DaysPastDue`, `PostingYearMonth`, `OpenAmountNumeric` (+ the measures of §5).

## 10. RAP architecture and service exposure

| Layer | Artifact |
|---|---|
| Business object | `/CCBJI/I_ARCS_OpenItem` — `define root view entity`, read-only |
| Projection | `/CCBJI/C_ARCS_OpenItem` — `provider contract transactional_query`, `@Search.searchable`, text associations, `@Semantics.amount.currencyCode` |
| UI | metadata extension: `@UI.lineItem` (41 columns, importance), `@UI.selectionField` (company, payer, bill-to, delivery plant, doc type, posting date, due date, billing plant, slip category, online flags), `@UI.facet` (General, Partners, Plants and Tour, Invoicing, Sales Organisation and People) |
| Analytics | `/CCBJI/I_ARCS_OpenItemCube` exposed directly (OData V4 – UI rejects `analytical_query`) |
| Services | `/CCBJI/UI_ARCS_ANALYTICS`→`/CCBJI/UI_ARCS_ANA_O4`; `/CCBJI/UI_ARCS_LIST`→`/CCBJI/UI_ARCS_LIST_O4` |
| Behavior | none (query only). Extension point: add a behavior definition + projection behavior if write actions are introduced |

OData test URL and publish troubleshooting: `03_rap_service/SERVICE_BINDINGS.md`.

## 11. UI implementation

| File | Role |
|---|---|
| `04_ui_app/webapp/manifest.json` | OVP app `ccbji.arcs.dashboard`, OData V4 `mainModel`, 8 cards, controller extension registration, inbound `ARCurrentStats-display` |
| `04_ui_app/webapp/annotations/annotation.xml` | `Aggregation.ApplySupported` (groupable / aggregatable), `CustomAggregate`, `Analytics.Measure/Dimension`, per card `UI.Chart`, `UI.PresentationVariant` (sorted by dimension), `UI.DataPoint` |
| `04_ui_app/webapp/ext/MainExt.controller.js` | defaults, chart/table switch, list dialog, Excel export |
| `04_ui_app/webapp/i18n/i18n.properties` | card titles (add `i18n_ja.properties` for Japanese) |
| `05_ui_list_report/webapp/manifest.json` | Fiori elements V4 list report + object page on `ArCurrentStats` |
| `ui5.yaml`, `ui5-deploy.yaml`, `package.json` | VS Code / Fiori tools build and ABAP deployment (BSP `/CCBJI/ARCSDASH`) |

`manifest.json` and `annotation.xml` were generated from one card table, so a card is changed in one place (id, chart type, dimension, measures, header measure).

## 12. Security
- **No write path;** no personal data beyond names already visible in the classic report (collection specialist, billing responsible).

## 13. Deployment
1. ADT: create objects in a `/CCBJI/` package in the order **wrappers → Raw/SaNet/DocKey → L1 → L2 → L3 → L4 → cube → projection + MDE → service definitions → bindings** (publish both).
2. `/IWFND/V4_ADMIN` cache cleanup after every cube change.
3. VS Code: `npm install`, fill `<host>`, `<client>`, `<package>`, `<transport>` in the yaml files, `npm start` (preview), `npm run deploy`.
4. `/UI2/SEMOBJ`: `ARCurrentStats`, `ARCurrentStatsList`; Launchpad Designer: catalog, target mappings (id = `sap.app.id`), tiles; transport.
5. **BTP / ABAP Cloud variant:** replace the wrapper views with released CDS views, APIs or replicated tables (the only code that changes); deploy the same UI via `mta.yaml` to the HTML5 Application Repository with a destination to the service; PA0002/UDMBPSEGMENTS/DSD data must be replicated or served through released APIs.

## 14. Test and reconciliation
`06_reconciliation/#ccbji#cl_arcs_recon.clas.abap` (run in ADT, F9) submits the classic report with the same selection, captures its ALV table through `CL_SALV_BS_RUNTIME_INFO`, reads `/CCBJI/I_ARCS_OpenItem`, and reports: rows only in either side, row count and amount differences per document, and per field the first mismatch and the number of rows that differ across all 40 mapped columns.

Suggested test set: (a) one company code, one month, all payers; (b) a tour-document payer (XE/ZX/ZY); (c) a payer with SA payments on invoices; (d) `S_OSFLAG = X`; (e) a billing-plant filter; (f) a credit memo reference (`RV/RW/XC/XV`); (g) a customer with several sales areas. **Sign-off criterion: zero differences, or each remaining difference explained in §15.2 and accepted by the business.**

Dashboard checks: every card returns data for the default filter; the card header equals the sum of its chart; the dialog row count equals the report row count for the clicked value; the `$apply` smoke test in `SERVICE_BINDINGS.md` returns rows.

## 15. Assumptions, deviations, decisions, risks

### 15.1 Assumptions
1. Backend is S/4HANA with the objects the report uses (`/CCEJ/*`, `/DSD/*`, HCM PA0002, UDM credit management).
2. One billing plant / sales plant / delivery plant per customer across its sales areas; one sales order per invoice; one tour row per tour id. Where the data has several, the wrapper takes `max()` (non-blank preferred, deterministic) — the classic report took an arbitrary first row. **The reconciliation (g) proves or disproves this.**
3. TVARVC `/CCBJI/RTR_KTOKD_ONLINEFLAG` holds only single values (`I`/`EQ`).
4. Single currency per company-code group (JPY).

### 15.2 Intended deviations from the classic report

| ID | Difference | Reason / effect |
|---|---|---|
| D1 | No access control is delivered with this code; classic report's company-code authority check is not replicated | out of scope |
| D2 | SA netting also looks at invoices outside the chosen posting-date range (classic: only invoices selected by the same criteria) | a cube cannot depend on the user's filter; the SA row is hidden/netted whenever its invoice is open. Differs only for SA/invoice pairs split across the date range |
| D3 | Due date = released `NetDueDate`, not `DETERMINE_DUE_DATE` | the function module cannot run in CDS. Must be proven equal in test (credit memos with invoice reference are the risk); if not equal, the due-date rule moves into an AMDP or a calculated field |
| D4 | Billing-plant selection is a post-filter, not a KNVV select filter | only differs for customers whose sales areas have different billing plants |
| D5 | Online-settlement store flag is joined on the item's own company code (classic: any company code in the selection) | only differs when a store is registered in a different selected company code |
| D6 | PA0002 current record (end date 31.12.9999) | classic took any record |
| D7 | Collection specialist name = `I_User.UserDescription` | classic: last name + first name from the BAPI; same text if the user description is maintained that way |
| D8 | Amount ×100 workaround removed | currency semantics |
| D9 | Row counts for the same invoice are per item (same as BSID) | — |
| D10 | Posting month shown as `YYYY-MM` | language-neutral; Japanese month names would need a text view as in the reference |
| D11 | Selection validations replaced by value helps | no error messages |

### 15.3 Open decisions
- **O1 Payer mandatory?** The classic report makes Payer obligatory (a BSID read guard). HANA aggregation does not need it, and a dashboard is more useful without it, so the cube leaves it optional. To keep it: add `@Consumption.filter: { mandatory: true, selectionType: #RANGE }` on `Payer` in the cube.
- **O2 Aging buckets** 30/60/90 are the usual convention; confirm with Finance.
- **O3 Overdue = due date before today** (due today = not due); confirm.

### 15.4 Must be verified at first activation (could not be checked here — no system access)
1. Element names of released views: `I_OperationalAcctgDocItem` (`NetDueDate`, `BaselineDueDate`, `DocumentReferenceID`, `Reference1/2/3IDByBusinessPartner`, `ClearingAccountingDocument`, `AmountInTransactionCurrency`, `DebitCreditCode`), `I_Customer` (`CustomerName`, `CustomerAccountGroup`), `I_User` (`UserID`, `UserDescription`), `I_CalendarDate` (`YearMonth`, `CalendarYear`, `CalendarMonth`), value helps `I_Customer_VH`, `I_CompanyCodeStdVH`, `I_PlantStdVH`. Fix by ADT code completion.
2. Namespaced field names in the wrappers (`/ccej/knvv_zkznegwerks` …) and the real key/field names of `/ccej/tzktsd0004`, `/ccej/tzktsd0005`, `/dsd/hh_rahd`.
3. Join type compatibility (e.g. PERNR vs `/CCEJ/KNVV_ZKZBLLOPRCD`, tour id length, sales-route length): add `cast(... )` where activation complains.
4. `curr_to_decfloat_amount`, `dats_add_days`/`dats_days_between` with `$session.system_date` in the aging case expressions (guide pitfall: `$session` is not allowed as a CASE *operand*; here it is used inside comparisons/arguments, which should be fine). If rejected, move the date comparison to a join on `I_CalendarDate`.
5. UI layer (`MainExt.controller.js`, VizFrame access, filter-bar API names, `getFilters`) was written against UI5 1.120 patterns of the reference and **has not been run**. Test in `npm start` before deployment; the card definitions (manifest + annotation) are the more reliable part.
6. Performance on production volume: the L1–L4 stack has about 35 joins; HANA handles it, but check with the mandatory company-code + posting-date filter and ask Basis for index advice if the reads on the item table are slow (the classic trace showed BSID as the dominant cost).

## 16. File inventory (`Dashboard/`)

```
01_cds_wrappers/   /CCBJI/I_ARCS_W_*.asddls                (10 wrapper views)
02_cds_model/      /CCBJI/I_ARCS_OpenItemRaw, _SaNet, _DocKey, _OpenItemKeys, _OpenItemSales, _OpenItemMaster,
                   /CCBJI/I_ARCS_OpenItem, /CCBJI/I_ARCS_OpenItemCube
03_rap_service/    /CCBJI/C_ARCS_OpenItem (.asddls .asddlxs), /CCBJI/UI_ARCS_ANALYTICS.srvd, /CCBJI/UI_ARCS_LIST.srvd, two .srvb.xml binding descriptors, SERVICE_BINDINGS.md
04_ui_app/         Overview Page: webapp/manifest.json, Component.js, annotations/annotation.xml, ext/MainExt.controller.js,
                   i18n/, ui5.yaml, ui5-deploy.yaml, package.json
05_ui_list_report/ Fiori elements list report (manifest.json, Component.js, i18n)
06_reconciliation/ #ccbji#cl_arcs_recon.clas.abap
AR_Current_Stats_Dashboard_Design.md   (this document)
```

## Naming convention

All repository objects use the `/CCBJI/` namespace: CDS views `/CCBJI/I_ARCS_*`, projection `/CCBJI/C_ARCS_*`, service definitions and bindings `/CCBJI/UI_ARCS_*`, class `/CCBJI/CL_ARCS_RECON`, BSP `/CCBJI/ARCSDASH`. Because file names cannot contain `/`, files in this repo use `#CCBJI#` in place of `/CCBJI/` (abapGit style). The two longest wrappers were shortened to stay within the 30-character name limit (`..._W_OnlineAcctGrp`, `..._W_CollSpec`). Verify the namespaced OData URL and service namespace (`com.sap.gateway.srvd_a2x._ccbji_.ui_arcs_analytics.v0001`) against the generated `$metadata` after publishing.
