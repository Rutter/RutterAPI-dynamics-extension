#if PTE
page 71695 "RTR Bank Accounts API"
#else
page 71692580 "RTR Bank Accounts API"
#endif
{
    APIVersion = 'v2.0';
    EntityCaption = 'Bank Account';
    EntitySetCaption = 'Bank Accounts';
    DelayedInsert = true;
    EntityName = 'bankAccount';
    EntitySetName = 'bankAccounts';
    APIPublisher = 'Rutter';
    APIGroup = 'RutterAPI';
    PageType = API;
    SourceTable = "Bank Account";
    Extensible = false;
    ODataKeyFields = SystemId;

    layout
    {
        area(content)
        {
            repeater(Group)
            {
                field(id; Rec.SystemId)
                {
                    Caption = 'Id';
                    Editable = false;
                }
                field(number; Rec."No.")
                {
                    Caption = 'No.';
                }
                field(displayName; Rec.Name)
                {
                    Caption = 'Display Name';
                }
                field(bankAccPostingGroup; Rec."Bank Acc. Posting Group")
                {
                    Caption = 'Bank Acc. Posting Group';
                }
                field(accountId; GLAccount.SystemId)
                {
                    Caption = 'Account Id';
                }
                field(accountNumber; GLAccount."No.")
                {
                    Caption = 'Account No.';
                }
                field(accountName; GLAccount.Name)
                {
                    Caption = 'Account Name';
                }
                field(rutterAccountType; RutterAccountType)
                {
                    Caption = 'Rutter Account Type';

                    trigger OnValidate()
                    begin
                        Rec.Validate("RTR Account Type", RutterAccountType);
                    end;
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        BankAccPostingGroup: Record "Bank Account Posting Group";
        BankAccountTypeMgt: Codeunit "RTR Bank Account Type Mgt";
    begin
        Clear(GLAccount);
        if BankAccPostingGroup.Get(Rec."Bank Acc. Posting Group") then
            if GLAccount.Get(BankAccPostingGroup."G/L Account No.") then;
        RutterAccountType := BankAccountTypeMgt.GetAccountType(Rec);
    end;

    [ServiceEnabled]
    procedure importBankTransactions(TransactionsJson: Text): Text
    var
        BankFeedMgt: Codeunit "RTR Bank Feed Mgt";
    begin
        exit(BankFeedMgt.ImportTransactions(Rec, TransactionsJson));
    end;

    var
        GLAccount: Record "G/L Account";
        RutterAccountType: Enum "RTR Account Type";
}