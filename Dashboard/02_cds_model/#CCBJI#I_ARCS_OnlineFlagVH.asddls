@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Search help - online settlement flag'
@ObjectModel.resultSet.sizeCategory: #XS
define view entity /CCBJI/I_ARCS_OnlineFlagVH
  as select from I_Language
{
      @ObjectModel.text.element: [ 'FlagText' ]
      @EndUserText.label: 'Online Settlement'
  key cast( 'X' as abap.char( 1 ) )                      as IsOnlineSettlement,
      @Semantics.text: true
      @EndUserText.label: 'Description'
      cast( 'Online settlement' as abap.char( 30 ) )     as FlagText
}
where
  Language = $session.system_language

union all select from I_Language
{
  key cast( '' as abap.char( 1 ) )                       as IsOnlineSettlement,
      cast( 'Not online settlement' as abap.char( 30 ) ) as FlagText
}
where
  Language = $session.system_language
