@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: plant / site abbreviation (/CCEJ/TZKTFI0001)'
define view entity /CCBJI/I_ARCS_W_SiteName
  as select from /ccej/tzktfi0001
{
  key bukrs                     as CompanyCode,
  key zkzwerks                  as Plant,
      max( zkzpltnamea )        as PlantName
}
group by bukrs, zkzwerks
