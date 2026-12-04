#if PTE
codeunit 71697 "RTR Cust. Ledger Entry Mgt"
#else
codeunit 71692580 "RTR Cust. Ledger Entry Mgt"
#endif
{
    procedure UnapplyAndReverse(var CustLedgEntry: Record "Cust. Ledger Entry")
    var
        TempReversalEntry: Record "Reversal Entry" temporary;
    begin
        if CustLedgEntry.Reversed then
            Error(AlreadyReversedErr, CustLedgEntry."Entry No.");

        while UnapplyNextApplication(CustLedgEntry."Entry No.") do;

        TempReversalEntry.SetHideDialog(true);
        TempReversalEntry.SetHideWarningDialogs();
        TempReversalEntry.ReverseTransaction(CustLedgEntry."Transaction No.");

        CustLedgEntry.Get(CustLedgEntry."Entry No.");
    end;

    local procedure UnapplyNextApplication(EntryNo: Integer): Boolean
    var
        DtldCustLedgEntry: Record "Detailed Cust. Ledg. Entry";
        CustLedgEntry: Record "Cust. Ledger Entry";
        TempApplyUnapplyParameters: Record "Apply Unapply Parameters" temporary;
        CustEntryApplyPostedEntries: Codeunit "CustEntry-Apply Posted Entries";
    begin
        DtldCustLedgEntry.SetCurrentKey("Cust. Ledger Entry No.", "Entry Type");
        DtldCustLedgEntry.SetRange("Cust. Ledger Entry No.", EntryNo);
        DtldCustLedgEntry.SetRange("Entry Type", DtldCustLedgEntry."Entry Type"::Application);
        DtldCustLedgEntry.SetRange(Unapplied, false);
        if not DtldCustLedgEntry.FindLast() then
            exit(false);

        CustLedgEntry.Get(EntryNo);
        TempApplyUnapplyParameters.CopyFromCustLedgEntry(CustLedgEntry);
        TempApplyUnapplyParameters."Document No." := DtldCustLedgEntry."Document No.";
        TempApplyUnapplyParameters."Posting Date" := DtldCustLedgEntry."Posting Date";
        CustEntryApplyPostedEntries.PostUnApplyCustomerCommit(DtldCustLedgEntry, TempApplyUnapplyParameters, false);
        exit(true);
    end;

    var
        AlreadyReversedErr: Label 'Customer ledger entry %1 has already been reversed.', Comment = '%1 = Entry No.';
}
