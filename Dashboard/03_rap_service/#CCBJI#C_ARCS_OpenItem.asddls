@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Current Status - list report projection'
@Metadata.allowExtensions: true
@Search.searchable: true
// Read-only RAP query projection (provider contract transactional_query):
// no behavior definition is required because the report has no write operations.
define root view entity /CCBJI/C_ARCS_OpenItem
  provider contract transactional_query
  as projection on /CCBJI/I_ARCS_OpenItem
{
  key CompanyCode,
  key FiscalYear,
  key AccountingDocument,
  key AccountingDocumentItem,
      @ObjectModel.text.element: [ 'DeliveryPlantName' ]
      DeliveryPlant,
      @Semantics.text: true
      DeliveryPlantName,
      @ObjectModel.text.element: [ 'PayerName' ]
      @Search: { defaultSearchElement: true, fuzzinessThreshold: 0.8 }
      Payer,
      @Semantics.text: true
      @Search: { defaultSearchElement: true, fuzzinessThreshold: 0.8 }
      PayerName,
      @ObjectModel.text.element: [ 'BillToName' ]
      BillToCustomer,
      @Semantics.text: true
      BillToName,
      @ObjectModel.text.element: [ 'SoldToName' ]
      SoldToCustomer,
      @Semantics.text: true
      SoldToName,
      DeliveryDate,
      @ObjectModel.text.element: [ 'ShipToName' ]
      ShipToCustomer,
      @Semantics.text: true
      ShipToName,
      @ObjectModel.text.element: [ 'DriverName' ]
      DriverCode,
      @Semantics.text: true
      DriverName,
      @ObjectModel.text.element: [ 'RouteName' ]
      RouteCode,
      @Semantics.text: true
      RouteName,
      DocumentType,
      PostingDate,
      CutoffDate,
      NetDueDate,
      DocumentDate,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      OpenAmount,
      InvoiceSendingMethod,
      InvoiceFormat,
      DeliverySlipAttach,
      @ObjectModel.text.element: [ 'SalesPlantName' ]
      SalesPlant,
      @Semantics.text: true
      SalesPlantName,
      @ObjectModel.text.element: [ 'BillingPlantName' ]
      BillingPlant,
      @Semantics.text: true
      BillingPlantName,
      @ObjectModel.text.element: [ 'RepEmployeeName' ]
      RepEmployee,
      @Semantics.text: true
      RepEmployeeName,
      @ObjectModel.text.element: [ 'CollectionSpecialistName' ]
      CollectionSpecialist,
      @Semantics.text: true
      CollectionSpecialistName,
      PaymentMethod,
      ReferenceDocument,
      ItemText,
      @ObjectModel.text.element: [ 'SalesOfficeName' ]
      SalesOffice,
      @Semantics.text: true
      SalesOfficeName,
      SalesRoute,
      GLAccount,
      DeliverySlipCategory,
      DebitCreditCode,
      TransactionCurrency,
      OpenAmountNumeric,
      IsOnlineSettlement,
      IsStandardScope,
      AgingBucket,
      DueStatus,
      DaysPastDue
}
