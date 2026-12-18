@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: sales document your-reference (VBKD-IHREZ)'
define view entity /CCBJI/I_ARCS_W_SalesRef
  as select from vbkd
{
  key vbeln         as SalesOrder,
      max( ihrez )  as YourReference
}
where ihrez <> ''
group by vbeln
