#if PTE
permissionset 71692 "RTR Rutter API"
{
    Caption = 'Rutter API';
    Access = Public;
    Assignable = true;
    Permissions = page "RTR Applied Vendor Entries API" = X,
        page "RTR Vendor Ledger Entries API" = X,
        codeunit "RTR Rutter Management" = X,
        page "RTR Related G/L Entries API" = X,
        codeunit "RTR Entry Application Mgt" = X,
        page "RTR Applied Cust. Entries API" = X,
        page "RTR Cust. Ledger Entries API" = X,
        page "RTR Bank Accounts API" = X,
        page "RTR Tax Areas API" = X,
        page "RTR Tax Details API" = X,
        page "RTR Tax Jurisdictions API" = X,
        page "RTR Tax Area Lines API" = X,
        page "RTR Gen. Jnl. Overrides API" = X,
        page "RTR Gen. Jnl. Setup API" = X,
        page "RTR Purch. Line Overrides API" = X,
        page "RTR P. Payables Setup API" = X,
        page "RTR Purch. Order Actions API" = X,
        page "RTR Tax Details Setup API" = X,
        codeunit "RTR Journal Line Mgt" = X,
        codeunit "RTR Suppress Apply Commit" = X,
        codeunit "RTR Bank Feed Mgt" = X,
        codeunit "RTR Cust. Ledger Entry Mgt" = X,
        codeunit "RTR Bank Account Type Mgt" = X,
        page "RTR Journal Batch Actions API" = X;
}
#else
permissionset 71692575 "RTR Rutter API"
{
    Caption = 'Rutter API';
    Access = Public;
    Assignable = true;
    Permissions = page "RTR Applied Vendor Entries API" = X,
        page "RTR Vendor Ledger Entries API" = X,
        codeunit "RTR Rutter Management" = X,
        page "RTR Related G/L Entries API" = X,
        codeunit "RTR Entry Application Mgt" = X,
        page "RTR Applied Cust. Entries API" = X,
        page "RTR Cust. Ledger Entries API" = X,
        page "RTR Bank Accounts API" = X,
        page "RTR Tax Areas API" = X,
        page "RTR Tax Details API" = X,
        page "RTR Tax Jurisdictions API" = X,
        page "RTR Tax Area Lines API" = X,
        page "RTR Gen. Jnl. Overrides API" = X,
        page "RTR Gen. Jnl. Setup API" = X,
        page "RTR Purch. Line Overrides API" = X,
        page "RTR P. Payables Setup API" = X,
        page "RTR Purch. Order Actions API" = X,
        page "RTR Tax Details Setup API" = X,
        codeunit "RTR Journal Line Mgt" = X,
        codeunit "RTR Suppress Apply Commit" = X,
        codeunit "RTR Bank Feed Mgt" = X,
        codeunit "RTR Cust. Ledger Entry Mgt" = X,
        codeunit "RTR Bank Account Type Mgt" = X,
        page "RTR Journal Batch Actions API" = X;
}
#endif