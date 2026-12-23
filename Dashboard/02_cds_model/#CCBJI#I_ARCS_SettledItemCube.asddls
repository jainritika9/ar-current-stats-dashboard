@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Current Status - settled invoices (KPI)'
@Analytics.dataCategory: #CUBE
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #COMPOSITE
// Counterpart of /CCBJI/I_ARCS_OpenItemRaw for the Settled KPI tile: customer invoices / debit items
// that are already cleared (the classic report reads only open items from BSID, never the cleared ones from BSAD).
// Settled share = settled items / (settled items + open debit items) for the same company code, posting date and customer.
define view entity /CCBJI/I_ARCS_SettledItemCube
  as select from I_OperationalAcctgDocItem as Item
{
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,

      Item.PostingDate,
      Item.ClearingDate,
      Item.Customer                                            as Payer,
      Item.AccountingDocumentType                              as DocumentType,
      Item.TransactionCurrency,

      @EndUserText.label: 'Settled Amount'
      @Aggregation.default: #SUM
      cast( abs( Item.AmountInTransactionCurrency ) as abap.dec( 23, 2 ) )
                                                               as SettledAmount,
      @EndUserText.label: 'Settled Items'
      @Aggregation.default: #SUM
      cast( 1 as abap.int4 )                                   as SettledItemCount
}
where Item.FinancialAccountType        = 'D'
  and Item.DebitCreditCode             = 'S'
  and Item.ClearingAccountingDocument <> ''
  and Item.Customer                   <> ''
