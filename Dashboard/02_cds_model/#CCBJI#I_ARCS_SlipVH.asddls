@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Search help - delivery slip attach'
@ObjectModel.resultSet.sizeCategory: #XS
define view entity /CCBJI/I_ARCS_SlipVH
  as select distinct from t053w
{
      @ObjectModel.text.element: [ 'DeliverySlipName' ]
      @EndUserText.label: 'Category'
  key vrsdg as DeliverySlipCategory,
      @Semantics.text: true
      @EndUserText.label: 'Description'
      vrstx as DeliverySlipName
}
where
  spras = $session.system_language
