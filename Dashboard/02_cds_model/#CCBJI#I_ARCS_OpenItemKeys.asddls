@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - L1 open items with SA netting'
@Metadata.ignorePropagatedAnnotations: true
define view entity /CCBJI/I_ARCS_OpenItemKeys
  as select from /CCBJI/I_ARCS_OpenItemRaw as Item
    left outer join /CCBJI/I_ARCS_SaNet     as SaNet
      on  SaNet.CompanyCode         = Item.CompanyCode
      and SaNet.Customer            = Item.Customer
      and SaNet.InvoiceNumber       = Item.AccountingDocument
      and SaNet.TransactionCurrency = Item.TransactionCurrency
    left outer join /CCBJI/I_ARCS_DocKey    as Parent
      on  Parent.CompanyCode        = Item.CompanyCode
      and Parent.Customer           = Item.Customer
      and Parent.AccountingDocument = Item.ReferenceDocument10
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
      cast( Item.SignedAmount + coalesce( SaNet.SaAmount, cast( 0 as abap.curr( 23, 2 ) ) )
            as abap.curr( 23, 2 ) )                       as OpenAmount,
      Item.PaymentMethod,
      Item.ItemText,
      Item.GLAccount,
      Item.ReferenceDocument,
      Item.ReferenceDocument10,
      Item.BillToCustomer,
      Item.SoldToCustomer,
      Item.ShipToCustomer,
      Item.IsTourDocument,
      Item.TourBillingDocument
}
// SA items that were netted into an invoice are not listed on their own
where not ( Item.DocumentType = 'SA' and Parent.AccountingDocument is not null )
