@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: customer sales data (KNVV, 1 row per customer)'
define view entity /CCBJI/I_ARCS_W_CustSales
  as select from knvv
{
  key kunnr                         as Customer,
      max( vwerk )                  as DeliveringPlant,
      max( vkbur )                  as SalesOffice,
      max( kvgr2 )                  as CustomerGroup2,
      max( /ccej/knvv_zkznegwerks ) as SalesPlant,
      max( /ccej/knvv_zkzblgwerks ) as BillingPlant,
      max( /ccej/knvv_zkzblloprcd ) as BillingResponsible
}
group by kunnr
