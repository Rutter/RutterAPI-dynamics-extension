#if PTE
tableextension 71694 "RTR Bank Acc. Reconciliation" extends "Bank Acc. Reconciliation"
{
    fields
    {
        field(71750; "RTR Bank Feed"; Boolean)
        {
            Caption = 'Rutter Bank Feed';
            Editable = false;
            DataClassification = SystemMetadata;
        }
    }
}
#else
tableextension 71692577 "RTR Bank Acc. Reconciliation" extends "Bank Acc. Reconciliation"
{
    fields
    {
        field(71692575; "RTR Bank Feed"; Boolean)
        {
            Caption = 'Rutter Bank Feed';
            Editable = false;
            DataClassification = SystemMetadata;
        }
    }
}
#endif
