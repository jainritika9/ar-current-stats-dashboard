@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: billing item -> sales order (VBRP)'
define view entity /CCBJI/I_ARCS_W_BillingItem
  as select from vbrp
{
  key vbeln         as BillingDocument,
      max( aubel )  as SalesOrder
}
group by vbeln
