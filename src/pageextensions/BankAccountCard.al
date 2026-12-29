#if PTE
pageextension 71693 "RTR Bank Account Card" extends "Bank Account Card"
#else
pageextension 71692576 "RTR Bank Account Card" extends "Bank Account Card"
#endif
{
    layout
    {
        addafter("Bank Acc. Posting Group")
        {
            field(RTRAccountType; Rec."RTR Account Type")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies whether Rutter treats this bank account as a bank account or a credit card. Leave blank to let Rutter detect it from the posting group.';
            }
        }
    }
}
