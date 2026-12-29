#if PTE
tableextension 71695 "RTR Bank Account" extends "Bank Account"
{
    fields
    {
        field(71750; "RTR Account Type"; Enum "RTR Account Type")
        {
            Caption = 'Rutter Account Type';
            DataClassification = CustomerContent;
        }
    }
}
#else
tableextension 71692578 "RTR Bank Account" extends "Bank Account"
{
    fields
    {
        field(71692575; "RTR Account Type"; Enum "RTR Account Type")
        {
            Caption = 'Rutter Account Type';
            DataClassification = CustomerContent;
        }
    }
}
#endif
