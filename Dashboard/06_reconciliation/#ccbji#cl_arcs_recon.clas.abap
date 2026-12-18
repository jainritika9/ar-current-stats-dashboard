"! Reconciliation tool: runs the classic report /CCEJ/RDFIARR_AR_CURRENT_STATS and the CDS
"! entity /CCBJI/I_ARCS_OpenItem for the same selection and compares them row by row.
"! Run in the DEVELOPMENT system that holds the new CDS objects (F9 in ADT).
"! Prerequisite: the classic report must be able to run in the same system.
CLASS /CCBJI/CL_ARCS_RECON DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
    TYPES: ty_r_bukrs TYPE RANGE OF bukrs,
           ty_r_kunnr TYPE RANGE OF kunnr,
           ty_r_budat TYPE RANGE OF budat.
    METHODS run
      IMPORTING it_bukrs  TYPE ty_r_bukrs
                it_payer  TYPE ty_r_kunnr
                it_budat  TYPE ty_r_budat
                iv_online TYPE abap_bool DEFAULT abap_false
                io_out    TYPE REF TO if_oo_adt_classrun_out.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_map, classic TYPE string, cds TYPE string, END OF ty_map,
           ty_t_map TYPE STANDARD TABLE OF ty_map WITH EMPTY KEY,
           BEGIN OF ty_agg, key TYPE string, cnt TYPE i, amt TYPE decfloat34, idx TYPE i, END OF ty_agg,
           ty_t_agg TYPE HASHED TABLE OF ty_agg WITH UNIQUE KEY key.
    METHODS get_map RETURNING VALUE(rt_map) TYPE ty_t_map.
ENDCLASS.

CLASS /CCBJI/CL_ARCS_RECON IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    " ---- adjust the selection to reconcile ----
    run( it_bukrs = VALUE #( ( sign = 'I' option = 'EQ' low = '1000' ) )
         it_payer = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) )
         it_budat = VALUE #( ( sign = 'I' option = 'BT' low = '20260101' high = '20260131' ) )
         iv_online = abap_false
         io_out   = out ).
  ENDMETHOD.

  METHOD get_map.
    rt_map = VALUE #(
        ( classic = 'BUKRS' cds = 'COMPANYCODE' )
        ( classic = 'DELV_PLANT' cds = 'DELIVERYPLANT' )
        ( classic = 'DELV_PLANT_NAME' cds = 'DELIVERYPLANTNAME' )
        ( classic = 'PAYER' cds = 'PAYER' )
        ( classic = 'PAYER_NAME' cds = 'PAYERNAME' )
        ( classic = 'BILL_TO' cds = 'BILLTOCUSTOMER' )
        ( classic = 'BILL_TO_NAME' cds = 'BILLTONAME' )
        ( classic = 'SOLD_TO' cds = 'SOLDTOCUSTOMER' )
        ( classic = 'SOLD_NM' cds = 'SOLDTONAME' )
        ( classic = 'DELV_DATE' cds = 'DELIVERYDATE' )
        ( classic = 'SHIP_TO' cds = 'SHIPTOCUSTOMER' )
        ( classic = 'SHIP_TO_NAME' cds = 'SHIPTONAME' )
        ( classic = 'DRIVER_CD' cds = 'DRIVERCODE' )
        ( classic = 'DRIVER_NM' cds = 'DRIVERNAME' )
        ( classic = 'ROUTE_CD' cds = 'ROUTECODE' )
        ( classic = 'ROUTE_NM' cds = 'ROUTENAME' )
        ( classic = 'BELNR' cds = 'ACCOUNTINGDOCUMENT' )
        ( classic = 'DOC_TYPE' cds = 'DOCUMENTTYPE' )
        ( classic = 'POS_DATE' cds = 'POSTINGDATE' )
        ( classic = 'CUTOFF_DATE' cds = 'CUTOFFDATE' )
        ( classic = 'DUE_DATE' cds = 'NETDUEDATE' )
        ( classic = 'DOC_DATE' cds = 'DOCUMENTDATE' )
        ( classic = 'INV_SEND' cds = 'INVOICESENDINGMETHOD' )
        ( classic = 'INV_FORMAT' cds = 'INVOICEFORMAT' )
        ( classic = 'DELV_SLIP' cds = 'DELIVERYSLIPATTACH' )
        ( classic = 'SALES_PLT_CODE' cds = 'SALESPLANT' )
        ( classic = 'SALES_PLT_NAME' cds = 'SALESPLANTNAME' )
        ( classic = 'BILL_PLNT' cds = 'BILLINGPLANT' )
        ( classic = 'BILL_PLT_NAM' cds = 'BILLINGPLANTNAME' )
        ( classic = 'REP_EMP_CODE' cds = 'REPEMPLOYEE' )
        ( classic = 'REP_EMP_NAME' cds = 'REPEMPLOYEENAME' )
        ( classic = 'COLL_PAYER' cds = 'COLLECTIONSPECIALIST' )
        ( classic = 'COLL_PAYER_NAME' cds = 'COLLECTIONSPECIALISTNAME' )
        ( classic = 'PAY_MTHD' cds = 'PAYMENTMETHOD' )
        ( classic = 'XBLNR' cds = 'REFERENCEDOCUMENT' )
        ( classic = 'TEXT' cds = 'ITEMTEXT' )
        ( classic = 'VKBUR' cds = 'SALESOFFICE' )
        ( classic = 'BEZEI' cds = 'SALESOFFICENAME' )
        ( classic = 'ZKZPDCROUTE' cds = 'SALESROUTE' )
        ( classic = 'SAKNR' cds = 'GLACCOUNT' ) ).
  ENDMETHOD.

  METHOD run.
    FIELD-SYMBOLS <lt_classic> TYPE STANDARD TABLE.
    DATA lr_data TYPE REF TO data.
    DATA lt_osflag TYPE RANGE OF char1.

    " ---- 1. classic report: capture the ALV data instead of displaying it ----
    IF iv_online = abap_true.
      lt_osflag = VALUE #( ( sign = 'I' option = 'EQ' low = 'X' ) ).
    ENDIF.
    cl_salv_bs_runtime_info=>set( display = abap_false metadata = abap_false data = abap_true ).
    SUBMIT /ccej/rdfiarr_ar_current_stats
      WITH s_bukrs  IN it_bukrs
      WITH s_payer  IN it_payer
      WITH s_budat  IN it_budat
      WITH s_osflag IN lt_osflag
      AND RETURN.
    TRY.
        cl_salv_bs_runtime_info=>get_data_ref( IMPORTING r_data = lr_data ).
        ASSIGN lr_data->* TO <lt_classic>.
      CATCH cx_salv_bs_sc_runtime_info.
        io_out->write( 'Could not capture the classic ALV data (no rows or ALV not SALV-compatible).' ).
        cl_salv_bs_runtime_info=>clear_all( ).
        RETURN.
    ENDTRY.
    cl_salv_bs_runtime_info=>clear_all( ).

    " ---- 2. CDS ----
    SELECT * FROM /CCBJI/I_ARCS_OPENITEM
      WHERE CompanyCode IN @it_bukrs AND Payer IN @it_payer AND PostingDate IN @it_budat
        AND ( ( @iv_online = @abap_true  AND IsOnlineSettlement = 'X' )
           OR ( @iv_online = @abap_false AND IsStandardScope    = 'X' ) )
      INTO TABLE @DATA(lt_cds).

    " ---- 3. aggregate both sides on company code / payer / document ----
    DATA(lt_a_cl) = VALUE ty_t_agg( ).
    DATA(lt_a_cd) = VALUE ty_t_agg( ).
    LOOP AT <lt_classic> ASSIGNING FIELD-SYMBOL(<cl>).
      ASSIGN COMPONENT 'BUKRS' OF STRUCTURE <cl> TO FIELD-SYMBOL(<bukrs>).
      ASSIGN COMPONENT 'PAYER' OF STRUCTURE <cl> TO FIELD-SYMBOL(<payer>).
      ASSIGN COMPONENT 'BELNR' OF STRUCTURE <cl> TO FIELD-SYMBOL(<belnr>).
      ASSIGN COMPONENT 'AMT_TOTAL' OF STRUCTURE <cl> TO FIELD-SYMBOL(<amt>).
      DATA(lv_key) = |{ <bukrs> }/{ <payer> }/{ <belnr> }|.
      DATA lv_amt TYPE decfloat34.
      TRY. lv_amt = <amt>. CATCH cx_root. lv_amt = 0. ENDTRY.
      ASSIGN lt_a_cl[ key = lv_key ] TO FIELD-SYMBOL(<a>).
      IF sy-subrc <> 0.
        INSERT VALUE #( key = lv_key idx = sy-tabix ) INTO TABLE lt_a_cl ASSIGNING <a>.
        <a>-idx = sy-tabix.
      ENDIF.
      <a>-cnt += 1. <a>-amt += lv_amt.
    ENDLOOP.
    LOOP AT lt_cds ASSIGNING FIELD-SYMBOL(<cd>).
      lv_key = |{ <cd>-CompanyCode }/{ <cd>-Payer }/{ <cd>-AccountingDocument }|.
      ASSIGN lt_a_cd[ key = lv_key ] TO <a>.
      IF sy-subrc <> 0.
        INSERT VALUE #( key = lv_key idx = sy-tabix ) INTO TABLE lt_a_cd ASSIGNING <a>.
        <a>-idx = sy-tabix.
      ENDIF.
      <a>-cnt += 1. <a>-amt += <cd>-OpenAmountNumeric.
    ENDLOOP.

    " ---- 4. compare ----
    DATA(lv_only_cl) = 0. DATA(lv_only_cd) = 0. DATA(lv_cnt_diff) = 0. DATA(lv_amt_diff) = 0.
    LOOP AT lt_a_cl ASSIGNING FIELD-SYMBOL(<ac>).
      ASSIGN lt_a_cd[ key = <ac>-key ] TO FIELD-SYMBOL(<ad>).
      IF sy-subrc <> 0.
        lv_only_cl += 1.
        IF lv_only_cl <= 20. io_out->write( |Only in classic report: { <ac>-key }| ). ENDIF.
      ELSE.
        IF <ac>-cnt <> <ad>-cnt. lv_cnt_diff += 1.
          IF lv_cnt_diff <= 20. io_out->write( |Row count differs { <ac>-key }: classic { <ac>-cnt } / CDS { <ad>-cnt }| ). ENDIF.
        ENDIF.
        IF abs( <ac>-amt - <ad>-amt ) > CONV decfloat34( '0.005' ). lv_amt_diff += 1.
          IF lv_amt_diff <= 20. io_out->write( |Amount differs { <ac>-key }: classic { <ac>-amt } / CDS { <ad>-amt }| ). ENDIF.
        ENDIF.
      ENDIF.
    ENDLOOP.
    LOOP AT lt_a_cd ASSIGNING <ad>.
      IF NOT line_exists( lt_a_cl[ key = <ad>-key ] ).
        lv_only_cd += 1.
        IF lv_only_cd <= 20. io_out->write( |Only in CDS: { <ad>-key }| ). ENDIF.
      ENDIF.
    ENDLOOP.

    " ---- 5. field-by-field comparison for keys that exist once on both sides ----
    DATA(lt_map) = get_map( ).
    DATA lt_field_diff TYPE STANDARD TABLE OF ty_map WITH EMPTY KEY.
    DATA lt_diff_cnt TYPE SORTED TABLE OF ty_agg WITH UNIQUE KEY key.
    LOOP AT <lt_classic> ASSIGNING <cl>.
      ASSIGN COMPONENT 'BUKRS' OF STRUCTURE <cl> TO <bukrs>.
      ASSIGN COMPONENT 'PAYER' OF STRUCTURE <cl> TO <payer>.
      ASSIGN COMPONENT 'BELNR' OF STRUCTURE <cl> TO <belnr>.
      lv_key = |{ <bukrs> }/{ <payer> }/{ <belnr> }|.
      CHECK line_exists( lt_a_cl[ key = lv_key cnt = 1 ] ) AND line_exists( lt_a_cd[ key = lv_key cnt = 1 ] ).
      READ TABLE lt_cds ASSIGNING <cd> WITH KEY CompanyCode = <bukrs> Payer = <payer> AccountingDocument = <belnr>.
      CHECK sy-subrc = 0.
      LOOP AT lt_map ASSIGNING FIELD-SYMBOL(<m>).
        ASSIGN COMPONENT <m>-classic OF STRUCTURE <cl> TO FIELD-SYMBOL(<vc>).
        ASSIGN COMPONENT <m>-cds     OF STRUCTURE <cd> TO FIELD-SYMBOL(<vd>).
        CHECK <vc> IS ASSIGNED AND <vd> IS ASSIGNED.
        IF condense( |{ <vc> }| ) <> condense( |{ <vd> }| ).
          ASSIGN lt_diff_cnt[ key = <m>-classic ] TO <a>.
          IF sy-subrc <> 0.
            INSERT VALUE #( key = <m>-classic ) INTO TABLE lt_diff_cnt ASSIGNING <a>.
            io_out->write( |First difference in { <m>-classic } for { lv_key }: classic "{ <vc> }" / CDS "{ <vd> }"| ).
          ENDIF.
          <a>-cnt += 1.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    " ---- 6. summary ----
    io_out->write( |=============== RECONCILIATION SUMMARY ===============| ).
    io_out->write( |Classic rows: { lines( <lt_classic> ) }   CDS rows: { lines( lt_cds ) }| ).
    io_out->write( |Documents only in classic: { lv_only_cl }   only in CDS: { lv_only_cd }| ).
    io_out->write( |Documents with different row count: { lv_cnt_diff }   different amount: { lv_amt_diff }| ).
    LOOP AT lt_diff_cnt ASSIGNING <a>.
      io_out->write( |Field { <a>-key }: { <a>-cnt } rows differ| ).
    ENDLOOP.
    IF lv_only_cl = 0 AND lv_only_cd = 0 AND lv_cnt_diff = 0 AND lv_amt_diff = 0 AND lt_diff_cnt IS INITIAL.
      io_out->write( |RESULT: CDS and classic report are identical for this selection.| ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
