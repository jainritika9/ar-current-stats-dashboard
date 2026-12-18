/*
 * Controller extension for sap.ovp.app.Main  (registered in manifest.json).
 *
 * What it adds on top of the standard Overview Page (same pattern as the
 * Delivery Schedule Check dashboard):
 *   _applyDefaults      default Posting Date range + default scope in the filter bar
 *   _enhanceCards       chart / table switch and a "list" button on every chart card
 *   _cardTable          table view of a card, built from the chart's own data
 *   _openDialog         line-level list behind a bar / slice / card (uses current filters)
 *   _export             Excel export of that list (all report columns)
 *
 * NOTE: written against the OVP / VizFrame object model of UI5 1.120; it has not been
 * executed against a live system. Verify in the app preview (npm start) first.
 */
sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/Element",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/ui/model/json/JSONModel",
  "sap/m/Dialog", "sap/m/Button", "sap/m/Table", "sap/m/Column", "sap/m/ColumnListItem",
  "sap/m/Text", "sap/m/Title", "sap/m/Toolbar", "sap/m/ToolbarSpacer", "sap/m/SegmentedButton",
  "sap/m/SegmentedButtonItem", "sap/m/MessageToast", "sap/m/ObjectNumber",
  "sap/ui/export/Spreadsheet", "sap/ui/export/library"
], function (Controller, Element, Filter, FilterOperator, JSONModel, Dialog, Button, Table, Column,
             ColumnListItem, Text, Title, Toolbar, ToolbarSpacer, SegmentedButton, SegmentedButtonItem,
             MessageToast, ObjectNumber, Spreadsheet, exportLibrary) {
  "use strict";

  var ENTITY_SET = "ArCurrentStatsAnalytics";
  var MAX_ROWS   = 5000;

  // Dimension(s) each card can hand over to the list dialog, and what a stack means
  var POINT_KEYS = {
    arcs_total:     ["DueStatus"],
    arcs_aging:     ["AgingBucket"],
    arcs_plant:     ["DeliveryPlant"],
    arcs_collector: ["CollectionSpecialist"],
    arcs_office:    ["SalesOffice"],
    arcs_paymethod: ["PaymentMethod"],
    arcs_doctype:   ["DocumentType"],
    arcs_trend:     ["PostingYearMonth"]
  };
  var MEASURE_FILTER = {               // clicking a stack of these measures narrows the list
    OverdueAmount: { path: "DueStatus", value: "1" },
    NotDueAmount:  { path: "DueStatus", value: "0" }
  };

  // Columns of the classic ALV list (F_PREPARE_FCAT order) - CDS property, label, type
  var COLUMNS = [
    ["CompanyCode", "Company Code"], ["DeliveryPlant", "Delivery Plant"], ["DeliveryPlantName", "Delivery Plant Name"],
    ["Payer", "Payer"], ["PayerName", "Payer Name"], ["BillToCustomer", "Bill-To"], ["BillToName", "Bill-To Name"],
    ["SoldToCustomer", "Sold-To"], ["SoldToName", "Sold-To Name"], ["DeliveryDate", "Delivery Date", "date"],
    ["ShipToCustomer", "Ship-To"], ["ShipToName", "Ship-To Name"], ["DriverCode", "Driver Code"], ["DriverName", "Driver Name"],
    ["RouteCode", "Route Code"], ["RouteName", "Route Name"], ["AccountingDocument", "Invoice / Document"],
    ["DocumentType", "Doc. Type"], ["PostingDate", "Posting Date", "date"], ["CutoffDate", "Cut-off Date", "date"],
    ["NetDueDate", "Due Date", "date"], ["DocumentDate", "Document Date", "date"], ["OpenAmount", "Amount", "number"],
    ["TransactionCurrency", "Currency"], ["InvoiceSendingMethod", "Invoice Sending Method"], ["InvoiceFormat", "Invoice Format"],
    ["DeliverySlipAttach", "Delivery Slip Attach"], ["SalesPlant", "Sales Plant"], ["SalesPlantName", "Sales Plant Name"],
    ["BillingPlant", "Billing Plant"], ["BillingPlantName", "Billing Plant Name"], ["RepEmployee", "Billing Resp."],
    ["RepEmployeeName", "Billing Resp. Name"], ["CollectionSpecialist", "Collection Specialist"],
    ["CollectionSpecialistName", "Collection Specialist Name"], ["PaymentMethod", "Payment Method"],
    ["ReferenceDocument", "Reference"], ["ItemText", "Text"], ["SalesOffice", "Sales Office"],
    ["SalesOfficeName", "Sales Office Name"], ["SalesRoute", "Sales Route"], ["GLAccount", "GL Account"],
    ["DaysPastDue", "Days Past Due", "number"]
  ];
  var DIALOG_COLUMNS = ["CompanyCode", "Payer", "PayerName", "AccountingDocument", "DocumentType", "PostingDate",
    "NetDueDate", "OpenAmount", "TransactionCurrency", "DeliveryPlant", "BillingPlant", "CollectionSpecialistName",
    "DaysPastDue"];

  // Default filter values applied when the dashboard opens (edit here).
  var DEFAULT_COMPANY_CODE = "7827";
  var DEFAULT_DATE_FROM    = "2022-12-31";   // same as the classic report selection; "to" = today
  var DEFAULT_SCOPE        = "X";        // IsStandardScope = X (classic report with online-settlement flag blank)

  function pad(n) { return (n < 10 ? "0" : "") + n; }
  function ymd(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); }

  return {   // plain object: OVP merges it into sap.ovp.app.Main

    onInit: function () {
      var that = this;
      this._enhanceTries = 0;
      this.getView().addEventDelegate({
        onAfterRendering: function () {
          that._applyDefaults();
          that._scheduleEnhance();
        }
      });
    },

    // ------------------------------------------------------------------ filter bar
    _filterBar: function () {
      var o = this.getView().byId("ovpGlobalFilter");
      if (o) { return o; }
      return Element.registry.filter(function (e) { return e.isA("sap.ui.comp.smartfilterbar.SmartFilterBar"); })[0] || null;
    },

    // Posting date is mandatory (S_BUDAT OBLIGATORY in the report): default = current month.
    // Default scope = report default (online-settlement flag blank) -> IsStandardScope = X.
    _applyDefaults: function () {
      var that = this;
      if (this._defaultsDone) { return; }
      var oBar = this._filterBar();
      if (!oBar || !oBar.setFilterData) {                       // filter bar not rendered yet: retry
        if ((this._defaultTries = (this._defaultTries || 0) + 1) < 40) { setTimeout(function () { that._applyDefaults(); }, 500); }
        return;
      }
      this._defaultsDone = true;
      var from = DEFAULT_DATE_FROM;
      var to   = ymd(new Date());
      oBar.setFilterData({
        CompanyCode: { ranges: [{ exclude: false, operation: "EQ", keyField: "CompanyCode", value1: DEFAULT_COMPANY_CODE }] },
        PostingDate: { ranges: [{ exclude: false, operation: "BT", keyField: "PostingDate", value1: from, value2: to }] },
        IsStandardScope: { ranges: [{ exclude: false, operation: "EQ", keyField: "IsStandardScope", value1: DEFAULT_SCOPE }] }
      }, true);
      if (oBar.search) { setTimeout(function () { oBar.search(); }, 300); }   // same as pressing "Go"
    },

    _currentFilters: function () {
      var oBar = this._filterBar();
      var a = (oBar && oBar.getFilters && oBar.getFilters()) || [];
      return a;
    },

    // ------------------------------------------------------------------ card enhancement
    _scheduleEnhance: function () {
      var that = this;
      clearTimeout(this._enhanceTimer);
      this._enhanceTimer = setTimeout(function () {
        that._enhanceCards();
        if (++that._enhanceTries < 40) { that._scheduleEnhance(); }   // cards render asynchronously
      }, 1000);
    },

    _enhanceCards: function () {
      var that = this;
      Element.registry.filter(function (e) { return e.isA("sap.viz.ui5.controls.VizFrame"); })
        .forEach(function (oViz) {
          if (oViz.data("arcsDone")) { return; }
          var sCard = that._cardIdOf(oViz);
          if (!sCard || !POINT_KEYS[sCard]) { return; }
          var oParent = oViz.getParent();
          if (!oParent || !(oParent.insertItem || oParent.insertContent)) { return; }
          oViz.data("arcsDone", true);

          var oTable = null;
          var oSeg = new SegmentedButton({
            selectedKey: "chart",
            items: [new SegmentedButtonItem({ key: "chart", icon: "sap-icon://vertical-bar-chart" }),
                    new SegmentedButtonItem({ key: "table", icon: "sap-icon://table-view" })],
            selectionChange: function (oEvt) {
              var bTable = oEvt.getParameter("item").getKey() === "table";
              oViz.setVisible(!bTable);
              if (bTable) {
                if (oTable) { oParent.removeItem ? oParent.removeItem(oTable) : oParent.removeContent(oTable); oTable.destroy(); }
                oTable = that._cardTable(oViz);
                oParent.addItem ? oParent.addItem(oTable) : oParent.addContent(oTable);
              } else if (oTable) { oTable.setVisible(false); }
            }
          });
          var oList = new Button({ icon: "sap-icon://list", tooltip: "Line items", type: "Transparent",
            press: function () { that._openDialog(sCard, null, null); } });
          var oBar = new Toolbar({ content: [new ToolbarSpacer(), oSeg, oList] });
          oParent.insertItem ? oParent.insertItem(oBar, 0) : oParent.insertContent(oBar, 0);

          // click on a bar / slice / stack -> list dialog for exactly that selection
          oViz.attachSelectData(function (oEvt) {
            var aData = oEvt.getParameter("data") || [];
            if (aData.length) { that._openDialog(sCard, aData[0].data, oViz); }
          });
        });
    },

    _cardIdOf: function (oControl) {
      var o = oControl;
      while (o) {
        var sId = o.getId && o.getId();
        var m = sId && sId.match(/(arcs_[a-z]+)/);
        if (m) { return m[1]; }
        o = o.getParent && o.getParent();
      }
      return null;
    },

    // table view of the chart: one row per dimension value, one column per measure, plus total
    _cardTable: function (oViz) {
      var oDs = oViz.getDataset && oViz.getDataset();
      var oBinding = oDs && oDs.getBinding("data");
      var aCtx = (oBinding && oBinding.getCurrentContexts && oBinding.getCurrentContexts()) || [];
      var aRows = aCtx.map(function (c) { return c.getObject(); });
      var aDim = (oDs.getDimensions && oDs.getDimensions() || []).map(function (d) { return d.getBindingPath ? d.getBindingPath("value") : d.getName(); });
      var aMea = (oDs.getMeasures && oDs.getMeasures() || []).map(function (m) { return m.getBindingPath ? m.getBindingPath("value") : m.getName(); });
      var oT = new Table({ growing: true, growingThreshold: 50 });
      aDim.concat(aMea).concat(aMea.length > 1 ? ["Total"] : []).forEach(function (s) {
        oT.addColumn(new Column({ header: new Text({ text: s }) }));
      });
      aRows.forEach(function (r) {
        var cells = aDim.map(function (d) { return new Text({ text: r[d] }); });
        var tot = 0;
        aMea.forEach(function (m) { tot += Number(r[m]) || 0; cells.push(new ObjectNumber({ number: Number(r[m] || 0).toLocaleString() })); });
        if (aMea.length > 1) { cells.push(new ObjectNumber({ number: tot.toLocaleString() })); }
        oT.addItem(new ColumnListItem({ cells: cells }));
      });
      return oT;
    },

    // ------------------------------------------------------------------ list dialog
    _openDialog: function (sCard, oPoint, oViz) {
      var that = this;
      var aFilters = this._currentFilters().slice();
      var aTitle = [];
      if (oPoint) {
        POINT_KEYS[sCard].forEach(function (sProp) {
          var v = oPoint[sProp];
          if (v === undefined) { return; }
          aFilters.push(new Filter(sProp, FilterOperator.EQ, v));
          aTitle.push(v);
        });
        var sMea = oPoint.measureNames || oPoint["Measure Names"];
        if (sMea && MEASURE_FILTER[sMea]) {
          aFilters.push(new Filter(MEASURE_FILTER[sMea].path, FilterOperator.EQ, MEASURE_FILTER[sMea].value));
          aTitle.push(sMea);
        }
      }
      var oModel = this.getView().getModel("mainModel");
      var aSelect = COLUMNS.map(function (c) { return c[0]; })
        .concat(["FiscalYear", "AccountingDocumentItem"]);
      // line level request: no $apply, plain $select / $filter on the cube entity set
      var oList = oModel.bindList("/" + ENTITY_SET, null, [], aFilters, { $select: aSelect.join(","), $orderby: "PostingDate desc" });

      var oJson = new JSONModel({ rows: [], count: 0 });
      var oTable = new Table({ growing: true, growingThreshold: 100, sticky: ["ColumnHeaders"], width: "100%" });
      DIALOG_COLUMNS.forEach(function (p) {
        var c = COLUMNS.filter(function (x) { return x[0] === p; })[0];
        oTable.addColumn(new Column({ header: new Text({ text: c[1] }), hAlign: c[2] === "number" ? "End" : "Begin" }));
      });
      oTable.setModel(oJson);
      oTable.bindItems("/rows", new ColumnListItem({
        cells: DIALOG_COLUMNS.map(function (p) { return new Text({ text: "{" + p + "}" }); })
      }));

      var oDlg = new Dialog({
        title: "AR Current Status - line items" + (aTitle.length ? " - " + aTitle.join(" / ") : ""),
        contentWidth: "90%", contentHeight: "80%", resizable: true, draggable: true,
        content: [oTable],
        beginButton: new Button({ text: "Export to Excel", icon: "sap-icon://excel-attachment", press: function () {
          that._export(oJson.getProperty("/rows")); } }),
        endButton: new Button({ text: "Close", press: function () { oDlg.close(); } }),
        afterClose: function () { oDlg.destroy(); }
      });
      oDlg.setBusy(true); oDlg.open();
      oList.requestContexts(0, MAX_ROWS).then(function (aCtx) {
        var rows = aCtx.map(function (c) { return c.getObject(); });
        oJson.setProperty("/rows", rows); oJson.setProperty("/count", rows.length);
        oDlg.setBusy(false);
        if (rows.length >= MAX_ROWS) { MessageToast.show("Showing the first " + MAX_ROWS + " rows - narrow the filters for the rest."); }
      }).catch(function (e) { oDlg.setBusy(false); MessageToast.show("Could not read line items: " + (e && e.message)); });
    },

    _export: function (aRows) {
      var EdmType = exportLibrary.EdmType;
      var aCols = COLUMNS.map(function (c) {
        return { label: c[1], property: c[0],
                 type: c[2] === "date" ? EdmType.Date : (c[2] === "number" ? EdmType.Number : EdmType.String),
                 scale: c[0] === "OpenAmount" ? 2 : 0 };
      });
      new Spreadsheet({ workbook: { columns: aCols }, dataSource: aRows, fileName: "AR_Current_Status.xlsx" })
        .build().finally(function () { });
    }
  };
});
