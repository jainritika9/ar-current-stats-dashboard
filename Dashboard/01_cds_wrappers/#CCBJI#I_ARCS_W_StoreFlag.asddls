@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: online settlement flag per store (/CCEJ/TZKTSD0005)'
define view entity /CCBJI/I_ARCS_W_StoreFlag
  as select from /ccej/tzktsd0005
{
  key zkzfustorcd   as Customer,
  key zkzdcbukrs    as CompanyCode,
  key zkzonlineflg  as OnlineFlag
}
group by zkzfustorcd, zkzdcbukrs, zkzonlineflg
