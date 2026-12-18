@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: employee name, current record (PA0002)'
define view entity /CCBJI/I_ARCS_W_EmployeeName
  as select from pa0002
{
  key pernr         as Employee,
      max( lnamk )  as LastNameKatakana,
      max( fnamk )  as FirstNameKatakana
}
where endda = '99991231'
group by pernr
