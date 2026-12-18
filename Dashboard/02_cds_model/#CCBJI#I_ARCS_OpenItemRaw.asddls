@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - open customer items (replaces BSID)'
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
// Open customer line items = what the classic report read from BSID:
// account type D and not cleared.
define view entity /CCBJI/I_ARCS_OpenItemRaw
  as select from I_OperationalAcctgDocItem as Item
    left outer to one join I_JournalEntry  as Header
      on  Header.CompanyCode        = Item.CompanyCode
      and Header.FiscalYear         = Item.FiscalYear
      and Header.AccountingDocument = Item.AccountingDocument
{
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,
      Item.Customer,
      Item.AccountingDocumentType                                   as DocumentType,
      Item.PostingDate,
      Item.DocumentDate,
      Item.DueCalculationBaseDate                                   as CutoffDate,
      Item.NetDueDate,
      Item.DebitCreditCode,
      Item.TransactionCurrency,
      // BSID-WRBTR * (-1 if SHKZG = 'H')  -> credit items negative
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      cast( case when Item.DebitCreditCode = 'H'
                 then abs( Item.AmountInTransactionCurrency ) * -1
                 else abs( Item.AmountInTransactionCurrency ) end
            as abap.curr( 23, 2 ) )                                 as SignedAmount,
      Item.PaymentMethod,
      Item.DocumentItemText                                         as ItemText,
      Item.GLAccount,
      Header.DocumentReferenceID                                    as ReferenceDocument,
      // first 10 characters of XBLNR: invoice number for SA/XC/XV items (XBLNR+0(10))
      cast( substring( Header.DocumentReferenceID, 1, 10 ) as abap.char( 10 ) )
                                                                    as ReferenceDocument10,
      // XREF1 / XREF2 / XREF3 = bill-to / sold-to / ship-to customer
      cast( substring( Item.Reference1IDByBusinessPartner, 1, 10 ) as abap.char( 10 ) )
                                                                    as BillToCustomer,
      cast( substring( Item.Reference2IDByBusinessPartner, 1, 10 ) as abap.char( 10 ) )
                                                                    as SoldToCustomer,
      cast( substring( Item.Reference3IDByBusinessPartner, 1, 10 ) as abap.char( 10 ) )
                                                                    as ShipToCustomer,
      // document types that carry a DSD tour in XBLNR (g_r_blart: XE, ZX, ZY)
      cast( case when Item.AccountingDocumentType = 'XE'
                   or Item.AccountingDocumentType = 'ZX'
                   or Item.AccountingDocumentType = 'ZY'
                 then 'X' else '' end as abap.char( 1 ) )           as IsTourDocument,
      // billing document used to reach the visit list (F_READ_RAHD):
      // RV/RW -> own document, SA/XC/XV -> XBLNR+0(10), others -> none
      cast( case when Item.AccountingDocumentType = 'RV'
                   or Item.AccountingDocumentType = 'RW'
                 then Item.AccountingDocument
                 when Item.AccountingDocumentType = 'SA'
                   or Item.AccountingDocumentType = 'XC'
                   or Item.AccountingDocumentType = 'XV'
                 then substring( Header.DocumentReferenceID, 1, 10 )
                 else '' end as abap.char( 10 ) )                   as TourBillingDocument
}
where Item.FinancialAccountType         = 'D'
  and Item.ClearingAccountingDocument   = ''
  and Item.Customer                    <> ''
