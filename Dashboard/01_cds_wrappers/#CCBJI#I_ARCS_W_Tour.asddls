@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: DSD tour header (/DSD/HH_RAHD)'
define view entity /CCBJI/I_ARCS_W_Tour
  as select from /dsd/hh_rahd
{
  key tour_id          as TourId,
      max( driver )    as Driver,
      max( codriver )  as CoDriver,
      max( plant )     as Plant
}
group by tour_id
