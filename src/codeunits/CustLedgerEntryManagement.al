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
        CheckOnlyCustomerEntryInTransaction(CustLedgEntry);

        while UnapplyNextApplication(CustLedgEntry."Entry No.") do;

        TempReversalEntry.SetHideDialog(true);
        TempReversalEntry.SetHideWarningDialogs();
        TempReversalEntry.ReverseTransaction(CustLedgEntry."Transaction No.");

        CustLedgEntry.Get(CustLedgEntry."Entry No.");
    end;

    local procedure CheckOnlyCustomerEntryInTransaction(CustLedgEntry: Record "Cust. Ledger Entry")
    var
        OtherCustLedgEntry: Record "Cust. Ledger Entry";
    begin
        OtherCustLedgEntry.SetCurrentKey("Transaction No.");
        OtherCustLedgEntry.SetRange("Transaction No.", CustLedgEntry."Transaction No.");
        OtherCustLedgEntry.SetFilter("Entry No.", '<>%1', CustLedgEntry."Entry No.");
        if not OtherCustLedgEntry.IsEmpty() then
            Error(SharedTransactionErr, CustLedgEntry."Entry No.", CustLedgEntry."Transaction No.");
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
        SharedTransactionErr: Label 'Customer ledger entry %1 cannot be reversed because transaction %2 also contains other customer ledger entries, which would be reversed with it.', Comment = '%1 = Entry No., %2 = Transaction No.';
}
