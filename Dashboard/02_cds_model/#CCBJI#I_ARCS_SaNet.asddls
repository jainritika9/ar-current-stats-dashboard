@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - SA items netted per invoice reference'
@Metadata.ignorePropagatedAnnotations: true
// F_POPULATE_FINAL: SA (payment-on-account) items whose XBLNR equals an
// invoice number are added to that invoice's amount.
define view entity /CCBJI/I_ARCS_SaNet
  as select from /CCBJI/I_ARCS_OpenItemRaw as Sa
{
  key Sa.CompanyCode,
  key Sa.Customer,
  key Sa.ReferenceDocument10                  as InvoiceNumber,
  key Sa.TransactionCurrency,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      sum( Sa.SignedAmount )                  as SaAmount
}
where Sa.DocumentType = 'SA'
  and Sa.ReferenceDocument10 <> ''
group by Sa.CompanyCode, Sa.Customer, Sa.ReferenceDocument10, Sa.TransactionCurrency
