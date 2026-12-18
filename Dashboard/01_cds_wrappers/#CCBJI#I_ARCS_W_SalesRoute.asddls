@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: customer sales route (/CCEJ/TZKTSD0004)'
define view entity /CCBJI/I_ARCS_W_SalesRoute
  as select from /ccej/tzktsd0004
{
  key zkzkunnr             as Customer,
      max( zkzpdcroute )   as SalesRoute
}
group by zkzkunnr
