#if PTE
enum 71692 "RTR Account Type"
#else
enum 71692575 "RTR Account Type"
#endif
{
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ';
    }
    value(1; Bank)
    {
        Caption = 'Bank';
    }
    value(2; CreditCard)
    {
        Caption = 'Credit Card';
    }
}
