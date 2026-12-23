@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Current Status - analytical cube'
@Analytics.dataCategory: #CUBE
@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #COMPOSITE
define view entity /CCBJI/I_ARCS_OpenItemCube
  as select from /CCBJI/I_ARCS_OpenItem as Item
    left outer join I_CalendarDate as Cal
      on Cal.CalendarDate = Item.PostingDate
    // descriptions shown next to the code in the filter bar
    left outer join I_CompanyCode as CoCode
      on CoCode.CompanyCode = Item.CompanyCode
    left outer join I_AccountingDocumentTypeText as DocTypeText
      on  DocTypeText.AccountingDocumentType = Item.DocumentType
      and DocTypeText.Language               = $session.system_language
{
  // mandatory filters (report: S_BUKRS, S_BUDAT are OBLIGATORY)
  @Consumption.filter: { mandatory: true, selectionType: #RANGE }
  @Consumption.valueHelpDefinition: [ { entity: { name: 'I_CompanyCodeStdVH', element: 'CompanyCode' } } ]
      @ObjectModel.text.element: [ 'CompanyCodeName' ]
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,

      @Semantics.text: true
      CoCode.CompanyCodeName,

      // ---- posting date: mandatory interval filter (S_BUDAT OBLIGATORY) ----
      @Consumption.filter: { mandatory: true, selectionType: #INTERVAL }
      Item.PostingDate,

      @ObjectModel.text.element: [ 'PayerName' ]
      @Consumption.filter.selectionType: #RANGE
      Item.Payer,
      @Semantics.text: true
      Item.PayerName,
      @ObjectModel.text.element: [ 'BillToName' ]
      Item.BillToCustomer,
      @Semantics.text: true
      Item.BillToName,
      @ObjectModel.text.element: [ 'SoldToName' ]
      Item.SoldToCustomer,
      @Semantics.text: true
      Item.SoldToName,
      @ObjectModel.text.element: [ 'ShipToName' ]
      Item.ShipToCustomer,
      @Semantics.text: true
      Item.ShipToName,

      @ObjectModel.text.element: [ 'DeliveryPlantName' ]
      Item.DeliveryPlant,
      @Semantics.text: true
      Item.DeliveryPlantName,
      @ObjectModel.text.element: [ 'BillingPlantName' ]
      Item.BillingPlant,
      @Semantics.text: true
      Item.BillingPlantName,
      @ObjectModel.text.element: [ 'SalesPlantName' ]
      Item.SalesPlant,
      @Semantics.text: true
      Item.SalesPlantName,

      @ObjectModel.text.element: [ 'RouteName' ]
      Item.RouteCode,
      @Semantics.text: true
      Item.RouteName,
      @ObjectModel.text.element: [ 'DriverName' ]
      Item.DriverCode,
      @Semantics.text: true
      Item.DriverName,

      @ObjectModel.text.element: [ 'SalesOfficeName' ]
      Item.SalesOffice,
      @Semantics.text: true
      Item.SalesOfficeName,
      Item.SalesRoute,

      @ObjectModel.text.element: [ 'CollectionSpecialistName' ]
      Item.CollectionSpecialist,
      @Semantics.text: true
      Item.CollectionSpecialistName,
      @ObjectModel.text.element: [ 'RepEmployeeName' ]
      Item.RepEmployee,
      @Semantics.text: true
      Item.RepEmployeeName,

      @ObjectModel.text.element: [ 'DocumentTypeName' ]
      Item.DocumentType,
      @Semantics.text: true
      DocTypeText.AccountingDocumentTypeName           as DocumentTypeName,
      Item.PaymentMethod,
      Item.GLAccount,
      Item.ReferenceDocument,
      Item.InvoiceSendingMethod,
      Item.InvoiceFormat,
      @ObjectModel.text.element: [ 'DeliverySlipAttach' ]
      Item.DeliverySlipCategory,
      @Semantics.text: true
      Item.DeliverySlipAttach,
      Item.TransactionCurrency,
      Item.IsOnlineSettlement,
      Item.IsStandardScope,

      // ---- dates ----
      Item.NetDueDate,
      Item.DocumentDate,
      Item.CutoffDate,
      Item.DeliveryDate,
      @ObjectModel.text.element: [ 'PostingYearMonthText' ]
      Cal.YearMonth                                    as PostingYearMonth,
      @Semantics.text: true
      cast( concat( concat( Cal.CalendarYear, '-' ), Cal.CalendarMonth ) as abap.char( 7 ) )
                                                       as PostingYearMonthText,

      // ---- due status / aging dimensions ----
      @ObjectModel.text.element: [ 'DueStatusText' ]
      Item.DueStatus,
      @Semantics.text: true
      cast( case Item.DueStatus when '1' then 'Overdue' else 'Not due' end as abap.char( 10 ) )
                                                       as DueStatusText,
      @ObjectModel.text.element: [ 'AgingBucketText' ]
      Item.AgingBucket,
      @Semantics.text: true
      cast( case Item.AgingBucket when '00' then 'Not due'
                                  when '01' then '1-30 days'
                                  when '02' then '31-60 days'
                                  when '03' then '61-90 days'
                                  else 'Over 90 days' end as abap.char( 14 ) )
                                                       as AgingBucketText,
      Item.DaysPastDue,

      // ---- measures (plain decimals: no unit reference, see guide pitfalls) ----
      @EndUserText.label: 'Open Amount'
      @Aggregation.default: #SUM
      Item.OpenAmountNumeric                           as OpenAmount,
      @EndUserText.label: 'Overdue Amount'
      @Aggregation.default: #SUM
      case when Item.DueStatus = '1' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as OverdueAmount,
      @EndUserText.label: 'Not Due Amount'
      @Aggregation.default: #SUM
      case when Item.DueStatus = '0' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as NotDueAmount,
      @EndUserText.label: 'Invoices / Debits'
      @Aggregation.default: #SUM
      case when Item.DebitCreditCode = 'S' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as DebitAmount,
      @EndUserText.label: 'Credits / Payments'
      @Aggregation.default: #SUM
      case when Item.DebitCreditCode = 'H' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as CreditAmount,
      @EndUserText.label: 'Open Invoices / Debit Items'
      @Aggregation.default: #SUM
      cast( case when Item.DebitCreditCode = 'S' then 1 else 0 end as abap.int4 )
                                                       as DebitItemCount,
      @EndUserText.label: 'Overdue 1-30 Days'
      @Aggregation.default: #SUM
      case when Item.AgingBucket = '01' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as Aging1To30Amount,
      @EndUserText.label: 'Overdue 31-60 Days'
      @Aggregation.default: #SUM
      case when Item.AgingBucket = '02' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as Aging31To60Amount,
      @EndUserText.label: 'Overdue 61-90 Days'
      @Aggregation.default: #SUM
      case when Item.AgingBucket = '03' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as Aging61To90Amount,
      @EndUserText.label: 'Overdue Over 90 Days'
      @Aggregation.default: #SUM
      case when Item.AgingBucket = '04' then Item.OpenAmountNumeric
           else cast( 0 as abap.dec( 23, 2 ) ) end     as AgingOver90Amount,
      @EndUserText.label: 'Open Items'
      @Aggregation.default: #SUM
      cast( 1 as abap.int4 )                           as ItemCount,
      @EndUserText.label: 'Overdue Items'
      @Aggregation.default: #SUM
      cast( case when Item.DueStatus = '1' then 1 else 0 end as abap.int4 )
                                                       as OverdueItemCount,
      @EndUserText.label: 'Not Due Items'
      @Aggregation.default: #SUM
      cast( case when Item.DueStatus = '0' then 1 else 0 end as abap.int4 )
                                                       as NotDueItemCount
}
