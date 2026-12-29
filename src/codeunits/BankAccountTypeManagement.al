#if PTE
codeunit 71698 "RTR Bank Account Type Mgt"
#else
codeunit 71692581 "RTR Bank Account Type Mgt"
#endif
{
    // A value set in Dynamics or through the API wins; blank means detect it on every read.
    procedure GetAccountType(BankAccount: Record "Bank Account"): Enum "RTR Account Type"
    begin
        if BankAccount."RTR Account Type" <> BankAccount."RTR Account Type"::" " then
            exit(BankAccount."RTR Account Type");
        exit(DetectAccountType(BankAccount));
    end;

    local procedure DetectAccountType(BankAccount: Record "Bank Account"): Enum "RTR Account Type"
    var
        PostingGroup: Record "Bank Account Posting Group";
        GLAccount: Record "G/L Account";
    begin
        if not PostingGroup.Get(BankAccount."Bank Acc. Posting Group") then
            exit("RTR Account Type"::Bank);
        if not GLAccount.Get(PostingGroup."G/L Account No.") then
            exit("RTR Account Type"::Bank);
        if GLAccount."Account Category" <> GLAccount."Account Category"::Liabilities then
            exit("RTR Account Type"::Bank);
        if IsDebtAccount(GLAccount) then
            exit("RTR Account Type"::Bank);
        exit("RTR Account Type"::CreditCard);
    end;

    // Loans and credit lines also post to liabilities, but they aren't cards.
    local procedure IsDebtAccount(GLAccount: Record "G/L Account"): Boolean
    var
        Category: Record "G/L Account Category";
        EntryNo: Integer;
        Depth: Integer;
    begin
        if HasDebtWords(GLAccount.Name) then
            exit(true);
        // Without read access the category check would fail the whole bankAccounts read.
        if not Category.ReadPermission() then
            exit(false);
        EntryNo := GLAccount."Account Subcategory Entry No.";
        while (EntryNo <> 0) and (Depth < 10) and Category.Get(EntryNo) do begin
            if Category."Additional Report Definition" = Category."Additional Report Definition"::"Financing Activities" then
                exit(true);
            if HasDebtWords(Category.Description) then
                exit(true);
            EntryNo := Category."Parent Entry No.";
            Depth += 1;
        end;
        exit(false);
    end;

    local procedure HasDebtWords(Description: Text): Boolean
    var
        Lower: Text;
    begin
        Lower := LowerCase(Description);
        exit(
            (StrPos(Lower, 'loan') > 0) or
            (StrPos(Lower, 'line of credit') > 0) or
            (StrPos(Lower, 'credit line') > 0) or
            (StrPos(Lower, 'note payable') > 0) or
            (StrPos(Lower, 'notes payable') > 0) or
            (StrPos(Lower, 'overdraft') > 0) or
            (StrPos(Lower, 'mortgage') > 0));
    end;
}
