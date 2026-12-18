@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - L2 sales order / visit list resolution'
@Metadata.ignorePropagatedAnnotations: true
// F_READ_VBAK + F_READ_RAHD: invoice -> billing item -> sales order -> VBKD
// your-reference (sales office/route) and VBAK visit list (tour key).
define view entity /CCBJI/I_ARCS_OpenItemSales
  as select from /CCBJI/I_ARCS_OpenItemKeys as Item
    left outer join /CCBJI/I_ARCS_W_BillingItem as BillOwn
      on BillOwn.BillingDocument = Item.AccountingDocument
    left outer join /CCBJI/I_ARCS_W_BillingItem as BillRef
      on BillRef.BillingDocument = Item.ReferenceDocument10
    left outer join /CCBJI/I_ARCS_W_BillingItem as BillTour
      on BillTour.BillingDocument = Item.TourBillingDocument
    left outer join /CCBJI/I_ARCS_W_SalesRef    as RefOwn
      on RefOwn.SalesOrder = BillOwn.SalesOrder
    left outer join /CCBJI/I_ARCS_W_SalesRef    as RefByRef
      on RefByRef.SalesOrder = BillRef.SalesOrder
    left outer join vbak                   as HdrTour
      on HdrTour.vbeln = BillTour.SalesOrder
{
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,
      Item.Customer,
      Item.DocumentType,
      Item.PostingDate,
      Item.DocumentDate,
      Item.CutoffDate,
      Item.NetDueDate,
      Item.DebitCreditCode,
      Item.TransactionCurrency,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      Item.OpenAmount,
      Item.PaymentMethod,
      Item.ItemText,
      Item.GLAccount,
      Item.ReferenceDocument,
      Item.BillToCustomer,
      Item.SoldToCustomer,
      Item.ShipToCustomer,
      Item.IsTourDocument,
      // F_READ_VBAK: own invoice found in VBRP -> use it (no fallback even if
      // VBKD has nothing); otherwise try the invoice named in XBLNR+0(10)
      cast( case when BillOwn.BillingDocument is not null
                 then RefOwn.YourReference
                 else RefByRef.YourReference end as abap.char( 12 ) ) as SalesRefText,
      // F_READ_RAHD / F_GET_DATA: tour id = '20' && XBLNR (tour documents)
      // or '20' && VBAK-XBLNR (visit list of the sales order)
      cast( case when Item.IsTourDocument = 'X'
                 then concat( '20', Item.ReferenceDocument )
                 when HdrTour.xblnr is not null
                  and HdrTour.xblnr <> ''
                 then concat( '20', HdrTour.xblnr )
                 else '' end as abap.char( 32 ) )                    as TourKey
}
