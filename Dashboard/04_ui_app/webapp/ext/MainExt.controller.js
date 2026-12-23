/*
 * Controller extension for sap.ovp.app.Main  (registered in manifest.json).
 *
 * What it adds on top of the standard Overview Page (same pattern as the
 * Delivery Schedule Check dashboard):
 *   _applyDefaults      default Posting Date range + default scope in the filter bar
 *   _refreshTiles       figures above the cards (open / overdue / not due, plants, customers)
 *   _enhanceCards       chart / table switch and a "list" button on every chart card
 *   _cardTable          table view of a card, built from the chart's own data
 *   _openDialog         line-level list behind a bar / slice / card (uses current filters)
 *   _export             Excel export of that list (all report columns)
 *
 * NOTE: written against the OVP / VizFrame object model of UI5 1.120; it has not been
 * executed against a live system. Verify in the app preview (npm start) first.
 */
sap.ui.define([
  "sap/ui/core/Core",
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/Element",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/ui/model/json/JSONModel",
  "sap/m/Dialog", "sap/m/Button", "sap/m/Table", "sap/m/Column", "sap/m/ColumnListItem",
  "sap/m/Text", "sap/m/Title", "sap/m/Toolbar", "sap/m/ToolbarSpacer", "sap/m/SegmentedButton",
  "sap/m/SegmentedButtonItem", "sap/m/MessageToast", "sap/m/ObjectNumber",
  "sap/ui/export/Spreadsheet", "sap/ui/export/library", "sap/m/ScrollContainer", "sap/m/HBox", "sap/m/VBox", "sap/m/Link"
], function (Core, Controller, Element, Filter, FilterOperator, JSONModel, Dialog, Button, Table, Column,
             ColumnListItem, Text, Title, Toolbar, ToolbarSpacer, SegmentedButton, SegmentedButtonItem,
             MessageToast, ObjectNumber, Spreadsheet, exportLibrary, ScrollContainer, HBox, VBox, Link) {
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
    arcs_trend:     ["PostingYearMonth"],
    arcs_customer:  ["Payer"]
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
    ["ReferenceDocument", "Reference"], ["SalesOffice", "Sales Office"],
    ["SalesOfficeName", "Sales Office Name"], ["SalesRoute", "Sales Route"], ["GLAccount", "GL Account"],
    ["DaysPastDue", "Days Past Due", "number"]
  ];
  var DIALOG_COLUMNS = ["CompanyCode", "Payer", "PayerName", "AccountingDocument", "DocumentType", "PostingDate",
    "NetDueDate", "OpenAmount", "TransactionCurrency", "DeliveryPlant", "BillingPlant", "CollectionSpecialistName",
    "DaysPastDue"];

  // Default filter values applied when the dashboard opens (edit here).
  var DEFAULT_COMPANY_CODE = "7827";
  var DEFAULT_DATE_FROM    = "2022-12-31";   // same as the classic report selection; "to" = today
  var CURRENCY             = "JPY";      // company code currency shown with amounts
  var DEFAULT_SCOPE        = "X";        // IsStandardScope = X (classic report with online-settlement flag blank)

  // copy of a filter array without IsStandardScope / IsOnlineSettlement (the settlement figures set their own scope)
  function withoutScope(aFilters) {
    return (aFilters || []).map(function (f) {
      if (!f) { return null; }
      if (f.aFilters && f.bAnd) {
        var inner = withoutScope(f.aFilters);
        return inner.length ? new Filter({ filters: inner, and: true }) : null;
      }
      return f.sPath === "IsStandardScope" || f.sPath === "IsOnlineSettlement" ? null : f;
    }).filter(Boolean);
  }

  // the settled (cleared) invoices only know these filter fields
  var SETTLED_PATHS = ["CompanyCode", "PostingDate", "Payer", "DocumentType"];
  function leafFilters(aFilters, aPaths, aOut) {
    aOut = aOut || [];
    (aFilters || []).forEach(function (f) {
      if (!f) { return; }
      if (f.aFilters) { leafFilters(f.aFilters, aPaths, aOut); } else if (aPaths.indexOf(f.sPath) >= 0) { aOut.push(f); }
    });
    return aOut;
  }

  function pad(n) { return (n < 10 ? "0" : "") + n; }
  function ymd(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); }

  return {   // plain object: OVP merges it into sap.ovp.app.Main

    onInit: function () {
      var that = this;
      this._enhanceTries = 0;
      // subscribed before the cards are created, so it runs first and they all see the added filter
      Core.getEventBus().subscribe("OVPGlobalfilter", "OVPGlobalFilterSeacrhfired", this._addStandardScope, this);   // (sic) OVP event name
      Core.getEventBus().subscribe("OVPGlobalfilter", "OVPGlobalFilterSeacrhfired", this._onSearch, this);           // after the scope was added
      this.getView().addEventDelegate({
        onAfterRendering: function () {
          that._applyDefaults();
          that._scheduleEnhance();
        }
      });
    },

    // ------------------------------------------------------------------ filter bar
    _filterBar: function () {                                  // sap.fe.macros.filterBar.FilterBarAPI of the OVP global filter
      return this.getView().byId("ovpGlobalMacroFilter") || null;
    },

    // Posting date is mandatory (S_BUDAT OBLIGATORY in the report): default = current month.
    // The report's standard scope (IsStandardScope = X) is not set here: because "Adapt Filters" would count a filter nobody can see.
    // _addStandardScope adds it to what the cards receive.
    _applyDefaults: function () {
      var that = this;
      if (this._defaultsDone) { return; }
      var oBar = this._filterBar();
      var ok = false;
      if (oBar && oBar.setFilterValues) {
        try {
          oBar.setFilterValues("CompanyCode", "EQ", DEFAULT_COMPANY_CODE);
          oBar.setFilterValues("PostingDate", "BT", [DEFAULT_DATE_FROM, ymd(new Date())]);   // one array argument
          ok = true;
        } catch (e) { ok = false; }                            // filter fields not created yet
      }
      if (!ok) {
        if ((this._defaultTries = (this._defaultTries || 0) + 1) < 40) { setTimeout(function () { that._applyDefaults(); }, 500); }
        return;
      }
      this._defaultsDone = true;
      setTimeout(function () { that._search(oBar, 1); }, 500);
    },

    // Same as pressing "Go". The filter bar rejects the call while it is still loading (slow logon or metadata): try again.
    _search: function (oBar, iTry) {
      var that = this;
      var fnRetry = function () {
        if (iTry < 15) { setTimeout(function () { that._search(oBar, iTry + 1); }, 1000); }
      };
      try {
        var oResult = oBar.triggerSearch();
        if (oResult && oResult.catch) { oResult.catch(fnRetry); }
      } catch (e) { fnRetry(); }
    },

    // OVP hands one filter array to every card (header figure and chart); extend it in place.
    // The cards read the AND group inside it, so the scope has to go into that group.
    _addStandardScope: function (sChannel, sEvent, aFilters) {
      if (!Array.isArray(aFilters)) { return; }
      var oGroup = aFilters[0];
      var aTarget = oGroup && oGroup.aFilters && oGroup.bAnd ? oGroup.aFilters : aFilters;
      if (aTarget.some(function (f) { return f && f.sPath === "IsStandardScope"; })) { return; }
      aTarget.push(new Filter("IsStandardScope", FilterOperator.EQ, DEFAULT_SCOPE));
    },

    onExit: function () {
      Core.getEventBus().unsubscribe("OVPGlobalfilter", "OVPGlobalFilterSeacrhfired", this._addStandardScope, this);
      Core.getEventBus().unsubscribe("OVPGlobalfilter", "OVPGlobalFilterSeacrhfired", this._onSearch, this);
    },

    // ------------------------------------------------------------------ tiles above the cards
    _onSearch: function (sChannel, sEvent, aFilters) { this._refreshTiles(Array.isArray(aFilters) ? aFilters.slice() : []); },

    // Settled KPI: cleared invoices vs still open invoices (same company code, posting date, customer, document type).
    // Own requests: if the settled view is not active yet the tile is simply left out.
    _readSettled: function (aFilters) {
      var oModel = this.getView().getModel("mainModel");
      var aSame = leafFilters(aFilters, SETTLED_PATHS);
      var read = function (sSet, oAgg) {
        return oModel.bindList("/" + sSet, null, [], aSame, { $$groupId: "$direct", $$aggregation: { aggregate: oAgg } })
          .requestContexts(0, 2).then(function (aCtx) { return aCtx.length ? aCtx[0].getObject() : {}; });
      };
      return Promise.all([
        read("ArSettledItems", { SettledItemsSum: { name: "SettledItemCount", with: "sum" }, SettledAmountSum: { name: "SettledAmount", with: "sum" } }),
        read(ENTITY_SET, { OpenItemsSum: { name: "DebitItemCount", with: "sum" }, OpenAmountSum: { name: "DebitAmount", with: "sum" } })
      ]).then(function (a) {
        return { settledItems: Number(a[0].SettledItemsSum) || 0, settledAmount: Number(a[0].SettledAmountSum) || 0,
                 openItems: Number(a[1].OpenItemsSum) || 0, openAmount: Number(a[1].OpenAmountSum) || 0 };
      }).catch(function (e) { console.warn("Settled KPI not available:", e && e.message); return null; });
    },

    // what the Settled tile is made of: settled vs still open invoices
    _openSettledSummary: function (o) {
      var fmt = function (v) { return Math.round(v).toLocaleString("en-US"); };
      var iAll = o.settledItems + o.openItems, nAll = o.settledAmount + o.openAmount;
      var pct = function (a, b) { return (b ? Math.round(a / b * 1000) / 10 : 0) + " %"; };
      var oTable = new Table({ width: "100%", columns: [
        new Column({ header: new Text({ text: "Invoices / debit items" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Items" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Share" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Amount (" + CURRENCY + ")" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Share" }) })
      ] });
      [["Settled (cleared)", o.settledItems, o.settledAmount], ["Still open", o.openItems, o.openAmount], ["Total billed", iAll, nAll]]
        .forEach(function (r) {
          oTable.addItem(new ColumnListItem({ cells: [new Text({ text: r[0] }), new Text({ text: fmt(r[1]) }), new Text({ text: pct(r[1], iAll) }),
            new Text({ text: fmt(r[2]) }), new Text({ text: pct(r[2], nAll) })] }));
        });
      var oDlg = new Dialog({ title: "Settled vs still open", contentWidth: "40rem", content: [oTable],
        endButton: new Button({ text: "Close", press: function () { oDlg.close(); } }), afterClose: function () { oDlg.destroy(); } });
      oDlg.open();
    },

    // Online settlement: payers registered as online-settlement stores. The standard scope leaves them out, so own request.
    _readSettlement: function (aFilters) {
      var oModel = this.getView().getModel("mainModel");
      var aSettle = withoutScope(aFilters).concat([new Filter("IsOnlineSettlement", FilterOperator.EQ, "X")]);
      return oModel.bindList("/" + ENTITY_SET, null, [], aSettle, {
        $$groupId: "$direct",
        $$aggregation: {
          aggregate: { OpenAmountSum: { name: "OpenAmount", with: "sum" }, ItemCountSum: { name: "ItemCount", with: "sum" } },
          group: { IsOnlineSettlement: {} }
        }
      }).requestContexts(0, 10).then(function (aCtx) {
        var r = aCtx.length ? aCtx[0].getObject() : {};
        return { items: Number(r.ItemCountSum) || 0, amount: Number(r.OpenAmountSum) || 0 };
      }).catch(function () { return null; });   // never blocks the other tiles
    },

    _refreshTiles: function (aFilters) {
      var that = this;
      var oPage = this.getView().byId("ovpCardPage");
      var oModel = this.getView().getModel("mainModel");
      if (!oPage || !oModel) { return; }
      var oList = oModel.bindList("/" + ENTITY_SET, null, [], aFilters, {
        $$groupId: "$direct",            // own request: if it fails, the cards still load
        $$aggregation: {
          // "with sum" as the cards use; the service rejects the short form aggregate(OpenAmount)
          aggregate: { OpenAmountSum: { name: "OpenAmount", with: "sum" }, ItemCountSum: { name: "ItemCount", with: "sum" } },
          group: { DeliveryPlant: {}, DeliveryPlantName: {}, Payer: {}, PayerName: {}, DueStatus: {} }
        }
      });
      Promise.all([oList.requestContexts(0, MAX_ROWS), this._readSettlement(aFilters), this._readSettled(aFilters)]).then(function (aRes) {
        var aCtx = aRes[0], oSettle = aRes[1], oDone = aRes[2];
        var rows = aCtx.map(function (c) { return c.getObject(); });
        var sum = function (list, p) { return list.reduce(function (n, r) { return n + (Number(r[p]) || 0); }, 0); };
        var distinct = function (p) { return rows.map(function (r) { return r[p]; }).filter(function (v, i, a) { return v && a.indexOf(v) === i; }).length; };
        var num = function (v) { return Math.round(v).toLocaleString("en-US"); };
        var iItems = sum(rows, "ItemCountSum");
        var tile = function (sTitle, sFigure, sSide, sFoot, sState, fnPress) {
          var oFigure = new Link({ text: sFigure, enabled: !!fnPress, press: fnPress || function () {} }).addStyleClass("arcsTileFigure");
          var oRow = new HBox({ alignItems: "Baseline", items: [oFigure] });
          if (sSide) { oRow.addItem(new Link({ text: sSide, press: fnPress }).addStyleClass("arcsTileSide")); }
          return new VBox({ items: [new Text({ text: sTitle }).addStyleClass("arcsTileTitle"), oRow,
            new Text({ text: sFoot }).addStyleClass("arcsTileFoot")] }).addStyleClass("arcsTile arcsTile" + sState);
        };
        var due = function (sStatus, sTitle, sFoot, sState) {
          var list = rows.filter(function (r) { return r.DueStatus === sStatus; });
          var n = sum(list, "ItemCountSum");
          var share = (iItems ? Math.round(n / iItems * 1000) / 10 : 0) + " % · " + num(sum(list, "OpenAmountSum")) + " " + CURRENCY;
          return tile(sTitle, num(n), share, sFoot, sState, function () { that._openDialog("arcs_total", { DueStatus: sStatus }, null, [sTitle]); });
        };
        if (that._tiles) { that._tiles.destroy(); }
        that._tiles = new HBox({ wrap: "Wrap", items: [
          tile("Open Items", num(iItems), num(sum(rows, "OpenAmountSum")) + " " + CURRENCY, "open items in the selection", "Neutral",
            function () { that._openDialog("arcs_total"); }),
          due("1", "Overdue", "net due date before today", "Bad"),
          due("0", "Not Yet Due", "net due date today or later", "Good"),
          tile("Delivery Plants", num(distinct("DeliveryPlant")), "", "plants with open items", "Neutral",
            function () { that._openGroupList("Delivery Plants", "arcs_plant", "DeliveryPlant", "DeliveryPlantName", rows); }),
          tile("Customers", num(distinct("Payer")), "", "payers with open items", "Neutral",
            function () { that._openGroupList("Customers", "arcs_customer", "Payer", "PayerName", rows); })
        ].concat(oDone ? [
          (function () {
            var iAll = oDone.settledItems + oDone.openItems;
            var sShare = (iAll ? Math.round(oDone.settledItems / iAll * 1000) / 10 : 0) + " % · " + num(oDone.settledAmount) + " " + CURRENCY;
            return tile("Settled", num(oDone.settledItems), sShare, "of billed invoices (settled + open)", "Good",
              function () { that._openSettledSummary(oDone); });
          }())
        ] : []).concat(oSettle ? [
          tile("Online Settlement", num(oSettle.items), num(oSettle.amount) + " " + CURRENCY, "online-settlement stores (separate)", "Neutral",
            function () { that._openDialog("arcs_total", null, null, ["Online settlement"], { settlement: true }); })
        ] : []) }).addStyleClass("arcsTiles");
        oPage.insertItem(that._tiles, 0);
      }).catch(function (e) { MessageToast.show("Could not read the summary figures: " + (e && e.message)); });
    },

    // list behind the Delivery Plants / Customers tile: one line per plant or payer, a click opens its line items
    _openGroupList: function (sTitle, sCard, sKey, sName, rows) {
      var that = this;
      var map = {};
      rows.forEach(function (r) {
        if (!r[sKey]) { return; }
        var g = map[r[sKey]] || (map[r[sKey]] = { key: r[sKey], name: r[sName] || "", items: 0, open: 0, overdue: 0 });
        g.items += Number(r.ItemCountSum) || 0;
        g.open += Number(r.OpenAmountSum) || 0;
        if (r.DueStatus === "1") { g.overdue += Number(r.OpenAmountSum) || 0; }
      });
      var aList = Object.keys(map).map(function (k) { return map[k]; }).sort(function (x, y) { return y.open - x.open; });
      var fmt = function (v) { return Math.round(v).toLocaleString("en-US"); };
      var oTable = new Table({ sticky: ["ColumnHeaders"], width: "100%", columns: [
        new Column({ header: new Text({ text: sKey === "Payer" ? "Customer" : "Plant" }) }),
        new Column({ header: new Text({ text: "Name" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Items" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Open Amount (" + CURRENCY + ")" }) }),
        new Column({ hAlign: "End", header: new Text({ text: "Overdue Amount (" + CURRENCY + ")" }) })
      ] });
      aList.forEach(function (g) {
        var oRow = {}; oRow[sKey] = g.key;
        oTable.addItem(new ColumnListItem({ type: "Active", press: function () {
          that._openDialog(sCard, oRow, null, [g.name || g.key]);
        }, cells: [new Text({ text: g.key }), new Text({ text: g.name }), new Text({ text: fmt(g.items) }),
                   new Text({ text: fmt(g.open) }), new Text({ text: fmt(g.overdue) })] }));
      });
      var oDlg = new Dialog({
        title: sTitle + " (" + aList.length + ") - click a line for its items",
        contentWidth: "60rem", contentHeight: "60%", resizable: true, draggable: true, content: [oTable],
        endButton: new Button({ text: "Close", press: function () { oDlg.close(); } }),
        afterClose: function () { oDlg.destroy(); }
      });
      oDlg.open();
    },

    // total of what the card shows, next to its buttons (nothing on the comparison cards)
    _cardTotal: function (oViz, sCard) {
      if (sCard === "arcs_plant" || sCard === "arcs_collector") { return ""; }
      var oDs = oViz.getDataset(), oBinding = oDs && oDs.getBinding("data");
      var oMeasure = oDs && oDs.getMeasures()[0], oInfo = oMeasure && oMeasure.getBindingInfo("value");
      if (!oBinding || !oInfo) { return ""; }
      var sPath = oInfo.parts[0].path;
      var n = oBinding.getCurrentContexts().reduce(function (t, c) { return t + (Number(c.getObject()[sPath]) || 0); }, 0);
      var bCount = /Count/.test(sPath);
      return (bCount ? "Items: " : "Total: ") + Math.round(n).toLocaleString("en-US") + (bCount ? "" : " " + CURRENCY);
    },

    _currentFilters: function () {
      var oBar = this._filterBar();
      var f = oBar && oBar.getFilters && oBar.getFilters();
      f = f && f.filters ? f.filters : f;                       // FilterBarAPI returns { filters: [..], parameters: {} }
      return f ? (Array.isArray(f) ? f : [f]) : [];
    },

    // ------------------------------------------------------------------ card enhancement
    _scheduleEnhance: function () {
      var that = this;
      clearTimeout(this._enhanceTimer);
      this._enhanceTimer = setTimeout(function () {
        that._enhanceCards();
        that._scheduleEnhance();                                     // cards render (and re-render) asynchronously
      }, 1000);
    },

    _enhanceCards: function () {
      var that = this;
      Element.registry.filter(function (e) { return e.isA("sap.viz.ui5.controls.VizFrame"); })
        .forEach(function (oViz) {
          if (oViz.data("arcsDone")) {
            var oText = oViz.data("arcsTotal");
            if (oText) { oText.setText(that._cardTotal(oViz, that._cardIdOf(oViz))); }
            return;
          }
          var sCard = that._cardIdOf(oViz);
          if (!sCard || !POINT_KEYS[sCard]) { return; }
          var oChart = oViz.getParent();                         // OVPVizDataHandler wraps the chart
          var oBox = oChart && oChart.getParent();               // VBox "vbLayout" of the card
          if (!oBox || !oBox.insertItem) { return; }
          oViz.data("arcsDone", true);
          that._keepFullAmounts(oViz, sCard);

          var oTable = null;
          var oSeg = new SegmentedButton({
            selectedKey: "chart",
            items: [new SegmentedButtonItem({ key: "chart", icon: "sap-icon://vertical-bar-chart", tooltip: "Chart" }),
                    new SegmentedButtonItem({ key: "table", icon: "sap-icon://table-view", tooltip: "Table" })],
            selectionChange: function (oEvt) {
              var bTable = oEvt.getParameter("item").getKey() === "table";
              if (oTable) { oTable.destroy(); oTable = null; }
              if (bTable) {
                var iHeight = oChart.getDomRef() ? oChart.getDomRef().offsetHeight : 0;
                oTable = new ScrollContainer({ vertical: true, horizontal: true, width: "100%",
                  height: (iHeight || 300) + "px", content: [that._cardTable(oViz)] });
                oBox.addItem(oTable);
              }
              oChart.setVisible(!bTable);
            }
          });
          var oList = new Button({ icon: "sap-icon://list", tooltip: "Line items", type: "Transparent",
            press: function () { that._openDialog(sCard); } });
          var oTotal = new Text({ text: that._cardTotal(oViz, sCard), wrapping: false });
          oViz.data("arcsTotal", oTotal);
          oBox.insertItem(new Toolbar({ content: [oTotal, new ToolbarSpacer(), oSeg, oList] }), 0);

          // click on a bar / slice / stack -> list dialog for exactly that selection
          oViz.attachSelectData(function (oEvt) {
            var aData = oEvt.getParameter("data") || [];
            if (!aData.length) { return; }
            var oData = aData[0].data;
            var oBinding = oViz.getDataset().getBinding("data");
            var oCtx = oBinding && oBinding.getCurrentContexts()[oData._context_row_number];
            if (!oCtx) { return; }
            var aText = Object.keys(oData).filter(function (k) { return /\.d$/.test(k); }).map(function (k) { return oData[k]; });
            that._openDialog(sCard, oCtx.getObject(), oData.measureNames, aText);
            // clear the highlight, otherwise the next click on the same bar only de-selects it
            setTimeout(function () { oViz.vizSelection([], { clearSelection: true }); }, 0);
          });
        });
    },

    // Full amounts instead of 7M / 67K. OVP sets its short format again whenever it redraws (new data, resize, ...),
    // so every later change of the chart properties gets ours on top.
    _keepFullAmounts: function (oViz, sCard) {
      var fnSet = oViz.setVizProperties;
      var sFormat = "#,##0";
      var fnLabel = function (oPart) {
        return Object.assign({}, oPart, { label: Object.assign({}, oPart && oPart.label, { formatString: sFormat }) });
      };
      oViz.setVizProperties = function (oProps) {
        var oNew = Object.assign({}, oProps);
        oNew.plotArea = Object.assign({}, oNew.plotArea);
        oNew.plotArea.dataLabel = Object.assign({}, oNew.plotArea.dataLabel,
          { visible: true, formatString: sFormat, hideWhenOverlap: sCard === "arcs_trend" });   // month labels would overlap
        oNew.valueAxis = fnLabel(oNew.valueAxis);
        oNew.valueAxis2 = fnLabel(oNew.valueAxis2);
        return fnSet.call(this, oNew);
      };
      oViz.setVizProperties({});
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

    // table view of the chart: the same grouped rows the chart shows, plus a total line
    _cardTable: function (oViz) {
      var oDs = oViz.getDataset();
      var oBinding = oDs.getBinding("data");
      var aRows = ((oBinding && oBinding.getCurrentContexts()) || []).map(function (c) { return c.getObject(); });
      var path = function (o, sProp) {
        var i = o.getBindingInfo(sProp);
        return i && i.parts && i.parts[0] ? i.parts[0].path : null;
      };
      var aDim = oDs.getDimensions().map(function (d) {
        return { label: d.getName(), path: path(d, "displayValue") || path(d, "value") };
      });
      var aMea = oDs.getMeasures().map(function (m) { return { label: m.getName(), path: path(m, "value") }; });
      var fmt = function (v) { return (Number(v) || 0).toLocaleString(); };
      var oT = new Table({ sticky: ["ColumnHeaders"] });
      aDim.forEach(function (c) { oT.addColumn(new Column({ header: new Text({ text: c.label }) })); });
      aMea.forEach(function (c) { oT.addColumn(new Column({ hAlign: "End", header: new Text({ text: c.label }) })); });
      var aSum = aMea.map(function () { return 0; });
      aRows.forEach(function (r) {
        var cells = aDim.map(function (c) { return new Text({ text: String(r[c.path] === undefined ? "" : r[c.path]) }); });
        aMea.forEach(function (c, i) { aSum[i] += Number(r[c.path]) || 0; cells.push(new Text({ text: fmt(r[c.path]) })); });
        oT.addItem(new ColumnListItem({ cells: cells }));
      });
      var aTotal = aDim.map(function (c, i) { return new Title({ text: i ? "" : "Total", level: "H6" }); });
      aSum.forEach(function (v) { aTotal.push(new Title({ text: fmt(v), level: "H6" })); });
      oT.addItem(new ColumnListItem({ cells: aTotal }));
      return oT;
    },

    // ------------------------------------------------------------------ list dialog
    _openDialog: function (sCard, oRow, sMeasure, aText, oOpts) {
      var that = this;
      var aFilters = this._currentFilters().slice();
      if (oOpts && oOpts.settlement) {                          // settlement tile: online-settlement stores instead of the standard scope
        aFilters = withoutScope(aFilters).concat([new Filter("IsOnlineSettlement", FilterOperator.EQ, "X")]);
      } else {
        this._addStandardScope(null, null, aFilters);           // same scope as the cards
      }
      var aTitle = (aText || []).slice();
      if (oRow) {
        POINT_KEYS[sCard].forEach(function (sProp) {
          var v = oRow[sProp];
          if (v === undefined || v === null) { return; }
          aFilters.push(new Filter(sProp, FilterOperator.EQ, v));
          if (!aText || !aText.length) { aTitle.push(v); }
        });
        // stacked / combined charts: the overdue or not-due part narrows the list further
        var sDue = /^Overdue/.test(sMeasure || "") ? "1" : (/^Not Due/.test(sMeasure || "") ? "0" : null);
        if (sDue !== null) {
          aFilters.push(new Filter("DueStatus", FilterOperator.EQ, sDue));
          aTitle.push(sDue === "1" ? "Overdue" : "Not due");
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
        cells: DIALOG_COLUMNS.map(function (p) {
          if (p !== "OpenAmount") { return new Text({ text: "{" + p + "}" }); }
          return new Text({ wrapping: false, text: { path: p, targetType: "any", formatter: function (v) {
            return v === null || v === undefined ? "" : Number(v).toLocaleString("en-US", { maximumFractionDigits: 2 }); } } });
        })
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
      // the export expects Date objects for date columns; the service returns "yyyy-mm-dd" strings
      var aData = aRows.map(function (r) {
        var o = Object.assign({}, r);
        COLUMNS.forEach(function (c) {
          if (c[2] !== "date" || !o[c[0]]) { return; }
          var p = String(o[c[0]]).split("-");
          o[c[0]] = new Date(p[0], p[1] - 1, p[2]);
        });
        return o;
      });
      new Spreadsheet({ workbook: { columns: aCols }, dataSource: aData, fileName: "AR_Current_Status.xlsx" })
        .build().finally(function () { });
    }
  };
});
