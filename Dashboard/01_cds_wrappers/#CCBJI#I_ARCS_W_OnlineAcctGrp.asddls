@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: account groups in scope (TVARVC /CCBJI/RTR_KTOKD_ONLINEFLAG)'
define view entity /CCBJI/I_ARCS_W_OnlineAcctGrp
  as select distinct from tvarvc
{
  key cast( substring( low, 1, 4 ) as abap.char( 4 ) ) as AccountGroup
}
where name = '/CCBJI/RTR_KTOKD_ONLINEFLAG'
  and sign = 'I'
  and opti = 'EQ'
