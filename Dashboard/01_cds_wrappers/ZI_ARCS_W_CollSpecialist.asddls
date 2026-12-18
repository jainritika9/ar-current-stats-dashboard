@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@VDM.viewType: #BASIC
@EndUserText.label: 'AR Stats wrapper: collection specialist per BP (UDMBPSEGMENTS)'
define view entity ZI_ARCS_W_CollSpecialist
  as select from udmbpsegments
{
  key partner                as Customer,
      max( coll_specialist ) as CollectionSpecialist
}
group by partner
