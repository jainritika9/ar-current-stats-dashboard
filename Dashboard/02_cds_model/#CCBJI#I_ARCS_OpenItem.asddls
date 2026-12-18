@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AR Current Status - open item (report row)'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
@VDM.viewType: #COMPOSITE
// One row = one row of the classic ALV list of /CCEJ/RDFIARR_AR_CURRENT_STATS.
// Root view entity so it can be exposed as a read-only RAP query BO and used
// as the single source for the analytical cube.
define root view entity /CCBJI/I_ARCS_OpenItem
  as select from /CCBJI/I_ARCS_OpenItemMaster as Item
    left outer join I_Customer                 as BillTo
      on BillTo.Customer = Item.BillToCustomer
    left outer join I_Customer                 as SoldTo
      on SoldTo.Customer = Item.SoldToCustomer
    left outer join I_Customer                 as ShipTo
      on ShipTo.Customer = Item.ShipToCustomer
    left outer join I_Customer                 as Driver
      on Driver.Customer = Item.DriverCode
    left outer join I_Customer                 as Route
      on Route.Customer = Item.RouteCode
    left outer join /CCBJI/I_ARCS_W_SiteName         as DelSite
      on  DelSite.CompanyCode = Item.CompanyCode
      and DelSite.Plant       = Item.DeliveryPlant
    left outer join /CCBJI/I_ARCS_W_SiteName         as BillSite
      on  BillSite.CompanyCode = Item.CompanyCode
      and BillSite.Plant       = Item.BillingPlant
    left outer join /CCBJI/I_ARCS_W_SiteName         as SalesSite
      on  SalesSite.CompanyCode = Item.CompanyCode
      and SalesSite.Plant       = Item.SalesPlant
    left outer join tvkbt                       as OfficeText
      on  OfficeText.vkbur = Item.SalesOffice
      and OfficeText.spras = $session.system_language
    left outer join tvv2t                       as FormatText
      on  FormatText.kvgr2 = Item.CustomerGroup2
      and FormatText.spras = $session.system_language
    left outer join t053b                       as SendText
      on  SendText.sregl = Item.PaymentAdviceRule
      and SendText.spras = $session.system_language
    left outer join t053w                       as SlipText
      on  SlipText.vrsdg = Item.DeliverySlipCategory
      and SlipText.spras = $session.system_language
    left outer join /CCBJI/I_ARCS_W_EmployeeName     as Rep
      on Rep.Employee = Item.RepEmployee
    left outer join I_User                     as CollUser
      on CollUser.UserID = Item.CollectionSpecialist
{
  key Item.CompanyCode,
  key Item.FiscalYear,
  key Item.AccountingDocument,
  key Item.AccountingDocumentItem,

      // ---- payer / partners ----
      @Consumption.valueHelpDefinition: [ { entity: { name: 'I_Customer_VH', element: 'Customer' } } ]
      Item.Customer                                   as Payer,
      Item.PayerName,
      Item.BillToCustomer,
      BillTo.CustomerName                             as BillToName,
      Item.SoldToCustomer,
      SoldTo.CustomerName                             as SoldToName,
      Item.ShipToCustomer,
      ShipTo.CustomerName                             as ShipToName,

      // ---- plants ----
      @Consumption.valueHelpDefinition: [ { entity: { name: 'I_PlantStdVH', element: 'Plant' } } ]
      Item.DeliveryPlant,
      DelSite.PlantName                               as DeliveryPlantName,
      Item.DeliveryDate,
      @Consumption.valueHelpDefinition: [ { entity: { name: 'I_PlantStdVH', element: 'Plant' } } ]
      Item.BillingPlant,
      BillSite.PlantName                              as BillingPlantName,
      Item.SalesPlant,
      SalesSite.PlantName                             as SalesPlantName,

      // ---- tour ----
      Item.DriverCode,
      Driver.CustomerName                             as DriverName,
      Item.RouteCode,
      Route.CustomerName                              as RouteName,

      // ---- document ----
      Item.DocumentType,
      Item.PostingDate,
      Item.CutoffDate,
      Item.NetDueDate,
      Item.DocumentDate,
      Item.DebitCreditCode,
      Item.TransactionCurrency,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      Item.OpenAmount,
      cast( curr_to_decfloat_amount( Item.OpenAmount ) as abap.dec( 23, 2 ) )
                                                      as OpenAmountNumeric,
      Item.PaymentMethod,
      Item.ReferenceDocument,
      Item.ItemText,
      Item.GLAccount,

      // ---- invoicing ----
      SendText.txt20                  as InvoiceSendingMethod,
      cast( case when FormatText.kvgr2 is not null
                 then concat( concat( Item.CustomerGroup2, ':' ), FormatText.bezei )
                 else '' end as abap.char( 25 ) )     as InvoiceFormat,
      Item.DeliverySlipCategory,
      SlipText.vrstx                       as DeliverySlipAttach,

      // ---- people ----
      Item.RepEmployee,
      concat_with_space( Rep.LastNameKatakana, Rep.FirstNameKatakana, 1 )
                                                      as RepEmployeeName,
      Item.CollectionSpecialist,
      CollUser.UserDescription                        as CollectionSpecialistName,

      // ---- sales organisation ----
      Item.SalesOffice,
      OfficeText.bezei                      as SalesOfficeName,
      Item.SalesRoute,

      // ---- online settlement scope (MOD-005) ----
      Item.IsOnlineSettlement,
      Item.IsStandardScope,

      // ---- dashboard helpers (not in the classic report) ----
      cast( case when Item.NetDueDate = '00000000'                                        then '00'
                 when Item.NetDueDate >= $session.system_date                             then '00'
                 when dats_add_days( Item.NetDueDate, 30, 'INITIAL' ) >= $session.system_date then '01'
                 when dats_add_days( Item.NetDueDate, 60, 'INITIAL' ) >= $session.system_date then '02'
                 when dats_add_days( Item.NetDueDate, 90, 'INITIAL' ) >= $session.system_date then '03'
                 else '04' end as abap.char( 2 ) )    as AgingBucket,
      cast( case when Item.NetDueDate = '00000000'              then '0'
                 when Item.NetDueDate <  $session.system_date   then '1'
                 else '0' end as abap.char( 1 ) )     as DueStatus,
      cast( coalesce( dats_days_between( Item.NetDueDate, $session.system_date ), 0 )
            as abap.int4 )                            as DaysPastDue
}
