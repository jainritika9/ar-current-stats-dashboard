@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - distinct open documents per customer'
@Metadata.ignorePropagatedAnnotations: true
// Existence helper: "does an open item with this document number exist for
// this customer" (used to hide SA items that were netted into an invoice).
define view entity /CCBJI/I_ARCS_DocKey
  as select distinct from /CCBJI/I_ARCS_OpenItemRaw as Doc
{
  key Doc.CompanyCode,
  key Doc.Customer,
  key Doc.AccountingDocument
}
