# Service bindings

Descriptors: `#CCBJI#UI_ARCS_ANA_O4.srvb.xml` and `#CCBJI#UI_ARCS_LIST_O4.srvb.xml` (abapGit-style). In ADT: right-click the service definition > New Service Binding, using the values in these files.

| Binding name (max 20)  | Binding type     | Service definition   | Used by                         |
|------------------------|------------------|----------------------|---------------------------------|
| /CCBJI/UI_ARCS_ANA_O4        | OData V4 - UI    | /CCBJI/UI_ARCS_ANALYTICS   | Overview Page dashboard         |
| /CCBJI/UI_ARCS_LIST_O4       | OData V4 - UI    | /CCBJI/UI_ARCS_LIST        | Fiori elements list report      |

Both: Activate, then Publish. If ADT reports "(Un-)Publishing ... in Customizing Client not allowed",
publish via SAP GUI: /IWFND/V4_ADMIN > Publish Service Groups > system alias LOCAL.
After any cube change that adds or renames a field: /IWFND/V4_ADMIN > service group > LOCAL >
Metadata > Cleanup Cache.

Smoke test (replace <client>; dates are examples):
/sap/opu/odata4/ccbji/ui_arcs_ana_o4/srvd_a2x/ccbji/ui_arcs_analytics/0001/ArCurrentStatsAnalytics
  ?$apply=filter(PostingDate ge 2026-01-01 and PostingDate le 2026-12-31 and CompanyCode eq '1000' and IsStandardScope eq 'X')
          /groupby((DeliveryPlant),aggregate(OpenAmount,OverdueAmount,ItemCount))&sap-client=<client>

## Search helps of the filter bar

The service definition `/CCBJI/UI_ARCS_ANALYTICS` exposes the value lists; `webapp/annotations/annotation.xml` links each filter field to one.

| Filter field | Entity set | Source |
|---|---|---|
| Company Code | CompanyCodeVH | I_CompanyCodeStdVH (SAP standard) |
| Customer (payer), Bill-To | CustomerVH | I_Customer_VH (SAP standard) |
| Delivery Plant, Billing Plant | PlantVH | I_PlantStdVH (SAP standard) |
| Journal Entry Type | DocumentTypeVH | I_AccountingDocumentTypeText (SAP standard) |
| Delivery Slip Attach | DeliverySlipVH | /CCBJI/I_ARCS_SlipVH (table T053W) |
| Online Settlement Flag | OnlineSettlementVH | /CCBJI/I_ARCS_OnlineFlagVH (two fixed values) |
| Posting Date, Net Due Date | - | standard date picker |

Activate the two /CCBJI/ views first, then the service definition. If new lists do not appear, clear the service metadata cache in /IWFND/V4_ADMIN.
