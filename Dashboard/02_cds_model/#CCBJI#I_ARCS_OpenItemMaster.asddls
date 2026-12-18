@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Stats - L3 master-data codes'
@Metadata.ignorePropagatedAnnotations: true
// Resolves every code of the report (plants, office, route, driver, scope
// flags). Texts are added one layer up so joins can use these derived codes.
define view entity /CCBJI/I_ARCS_OpenItemMaster
  as select from /CCBJI/I_ARCS_OpenItemSales as Item
    left outer join /CCBJI/I_ARCS_W_Tour          as Tour
      on Tour.TourId = Item.TourKey
    left outer join /CCBJI/I_ARCS_W_CustSales     as ShipKnvv
      on ShipKnvv.Customer = Item.ShipToCustomer
    left outer join /CCBJI/I_ARCS_W_CustSales     as PayerKnvv
      on PayerKnvv.Customer = Item.Customer
    left outer join /CCBJI/I_ARCS_W_CustSales     as BillKnvv
      on BillKnvv.Customer = Item.BillToCustomer
    left outer join knb1                    as BillCo
      on  BillCo.kunnr = Item.BillToCustomer
      and BillCo.bukrs = Item.CompanyCode
    left outer join vbrk                    as BillHdr
      on BillHdr.vbeln = Item.AccountingDocument
    left outer join likp                    as Delivery
      on Delivery.vbeln = BillHdr.xblnr
    left outer join /CCBJI/I_ARCS_W_CollSpec as Coll
      on Coll.Customer = Item.Customer
    left outer join /CCBJI/I_ARCS_W_SalesRoute    as PayerRoute
      on PayerRoute.Customer = Item.Customer
    left outer join I_Customer              as Payer
      on Payer.Customer = Item.Customer
    left outer join /CCBJI/I_ARCS_W_OnlineAcctGrp as ScopeGroup
      on ScopeGroup.AccountGroup = Payer.CustomerAccountGroup
    left outer join /CCBJI/I_ARCS_W_StoreFlag     as OnlineStore
      on  OnlineStore.Customer    = Item.Customer
      and OnlineStore.CompanyCode = Item.CompanyCode
      and OnlineStore.OnlineFlag  = 'X'
    left outer join /CCBJI/I_ARCS_W_StoreFlag     as OfflineStore
      on  OfflineStore.Customer    = Item.Customer
      and OfflineStore.CompanyCode = Item.CompanyCode
      and OfflineStore.OnlineFlag  = ''
{
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,
      Item.Customer,
      Payer.CustomerName                          as PayerName,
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
      Item.SalesRefText,

      // classic: DRIVER_CD = RAHD-CODRIVER, ROUTE_CD = RAHD-DRIVER (kept as is)
      Tour.CoDriver                               as DriverCode,
      Tour.Driver                                 as RouteCode,

      // F_PROCESS_DATA: tour plant for tour documents, else KNVV plant of
      // ship-to, else KNVV plant of payer
      cast( case when Item.IsTourDocument = 'X'
                  and Tour.Plant is not null
                  and Tour.Plant <> ''
                 then Tour.Plant
                 when ShipKnvv.Customer is not null
                 then ShipKnvv.DeliveringPlant
                 else PayerKnvv.DeliveringPlant end as abap.char( 4 ) )  as DeliveryPlant,
      Delivery.lfdat                               as DeliveryDate,

      // bill-to KNVV attributes
      BillKnvv.SalesPlant,
      BillKnvv.BillingPlant,
      BillKnvv.BillingResponsible                 as RepEmployee,
      BillKnvv.CustomerGroup2,
      // bill-to KNB1 attributes
      BillCo.sregl                                as PaymentAdviceRule,
      BillCo.vrsdg                                as DeliverySlipCategory,

      // sales office / route: sales order reference first, else payer KNVV /
      // sales-route table
      cast( case when Item.SalesRefText is not null and Item.SalesRefText <> ''
                 then substring( Item.SalesRefText, 1, 4 )
                 else PayerKnvv.SalesOffice end as abap.char( 4 ) )      as SalesOffice,
      cast( case when Item.SalesRefText is not null and Item.SalesRefText <> ''
                 then substring( Item.SalesRefText, 5, 4 )
                 when PayerKnvv.Customer is not null
                 then PayerRoute.SalesRoute
                 else '' end as abap.char( 10 ) )                        as SalesRoute,

      Coll.CollectionSpecialist,

      // MOD-005 online-settlement logic expressed as two row flags
      // 'X' mode      : keep payers that are registered with flag X
      // default mode  : drop payers whose account group is in TVARVC but that
      //                 are not registered with a blank flag
      cast( case when OnlineStore.Customer is not null
                 then 'X' else '' end as abap.char( 1 ) )                as IsOnlineSettlement,
      cast( case when ScopeGroup.AccountGroup is not null
                  and OfflineStore.Customer is null
                 then '' else 'X' end as abap.char( 1 ) )                as IsStandardScope
}
