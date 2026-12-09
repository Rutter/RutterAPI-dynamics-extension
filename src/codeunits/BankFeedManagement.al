#if PTE
codeunit 71696 "RTR Bank Feed Mgt"
#else
codeunit 71692579 "RTR Bank Feed Mgt"
#endif
{
    // Adds bank transactions to the bank account's open Rutter Payment Reconciliation Journal,
    // skipping any Transaction ID BC already holds. Any Error() rolls the whole call back.
    // Returns one {transactionId, statementNo, lineNo, duplicate} per transaction, in input order;
    // a duplicate also carries the existing line's date, amount, description, payee and memo.
    procedure ImportTransactions(var BankAccount: Record "Bank Account"; TransactionsJson: Text) ResultJson: Text
    var
        BankAccReconciliation: Record "Bank Acc. Reconciliation";
        TransactionsArray: JsonArray;
        TransactionToken: JsonToken;
        Results: JsonArray;
        TransactionIndex: Integer;
    begin
        if not TransactionsArray.ReadFrom(TransactionsJson) then
            Error('Invalid transactions payload: could not parse JSON.');
        if TransactionsArray.Count = 0 then
            Error('At least one transaction must be provided.');
        BankAccount.TestField(Blocked, false);

        BankAccReconciliation.LockTable();
        GetOrCreateJournal(BankAccount."No.", BankAccReconciliation);

        foreach TransactionToken in TransactionsArray do begin
            TransactionIndex += 1;
            if not TransactionToken.IsObject() then
                Error('%1: must be an object.', TransactionRef(TransactionIndex));
            Results.Add(ImportTransaction(BankAccReconciliation, TransactionToken.AsObject(), TransactionIndex));
        end;

        Results.WriteTo(ResultJson);
    end;

    local procedure GetOrCreateJournal(BankAccountNo: Code[20]; var BankAccReconciliation: Record "Bank Acc. Reconciliation")
    begin
        BankAccReconciliation.SetRange("Statement Type", BankAccReconciliation."Statement Type"::"Payment Application");
        BankAccReconciliation.SetRange("Bank Account No.", BankAccountNo);
        BankAccReconciliation.SetRange("RTR Bank Feed", true);
        if BankAccReconciliation.FindFirst() then
            exit;

        BankAccReconciliation.CreateNewBankPaymentAppBatch(BankAccountNo, BankAccReconciliation);
        BankAccReconciliation."RTR Bank Feed" := true;
        BankAccReconciliation.Modify();
    end;

    local procedure ImportTransaction(BankAccReconciliation: Record "Bank Acc. Reconciliation"; TransactionObject: JsonObject; TransactionIndex: Integer) Result: JsonObject
    var
        BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line";
        TransactionId: Text;
        TransactionDate: Date;
        Description: Text;
    begin
        TransactionId := GetText(TransactionObject, 'transactionId');
        if TransactionId = '' then
            Error('%1: "transactionId" is required.', TransactionRef(TransactionIndex));
        if StrLen(TransactionId) > MaxStrLen(BankAccReconciliationLine."Transaction ID") then
            Error('%1: "transactionId" is %2 characters, at most %3 allowed.', TransactionRef(TransactionIndex), StrLen(TransactionId), MaxStrLen(BankAccReconciliationLine."Transaction ID"));
        if not Evaluate(TransactionDate, GetText(TransactionObject, 'date'), 9) or (TransactionDate = 0D) then
            Error('%1: "date" must be a date in YYYY-MM-DD format.', TransactionRef(TransactionIndex));
        if not HasNumber(TransactionObject, 'amount') then
            Error('%1: "amount" must be a number.', TransactionRef(TransactionIndex));

        Result.Add('transactionId', TransactionId);
        if FindExistingLine(BankAccReconciliation."Bank Account No.", TransactionId, Result) then begin
            Result.Add('duplicate', true);
            exit;
        end;

        BankAccReconciliationLine."Statement Type" := BankAccReconciliation."Statement Type";
        BankAccReconciliationLine."Bank Account No." := BankAccReconciliation."Bank Account No.";
        BankAccReconciliationLine."Statement No." := BankAccReconciliation."Statement No.";
        BankAccReconciliationLine."Statement Line No." := NextLineNo(BankAccReconciliation);
        BankAccReconciliationLine.Validate("Transaction Date", TransactionDate);
        BankAccReconciliationLine.Validate("Statement Amount", GetDecimal(TransactionObject, 'amount'));
        Description := GetText(TransactionObject, 'description');
        BankAccReconciliationLine.Description := CopyStr(Description, 1, MaxStrLen(BankAccReconciliationLine.Description));
        BankAccReconciliationLine."Transaction Text" := CopyStr(Description, 1, MaxStrLen(BankAccReconciliationLine."Transaction Text"));
        BankAccReconciliationLine."Related-Party Name" := CopyStr(GetText(TransactionObject, 'payee'), 1, MaxStrLen(BankAccReconciliationLine."Related-Party Name"));
        BankAccReconciliationLine."Additional Transaction Info" := CopyStr(GetText(TransactionObject, 'memo'), 1, MaxStrLen(BankAccReconciliationLine."Additional Transaction Info"));
        BankAccReconciliationLine."Transaction ID" := CopyStr(TransactionId, 1, MaxStrLen(BankAccReconciliationLine."Transaction ID"));
        BankAccReconciliationLine.Insert(true);

        Result.Add('statementNo', BankAccReconciliationLine."Statement No.");
        Result.Add('lineNo', BankAccReconciliationLine."Statement Line No.");
        Result.Add('duplicate', false);
    end;

    // Open journals, posted payment reconciliations and posted bank reconciliations all keep the ID.
    // Adds the line found to Result; posted bank statement lines have no payee or memo.
    local procedure FindExistingLine(BankAccountNo: Code[20]; TransactionId: Text; var Result: JsonObject): Boolean
    var
        BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line";
        PostedPaymentReconLine: Record "Posted Payment Recon. Line";
        BankAccountStatementLine: Record "Bank Account Statement Line";
    begin
        BankAccReconciliationLine.SetRange("Bank Account No.", BankAccountNo);
        BankAccReconciliationLine.SetRange("Transaction ID", TransactionId);
        if BankAccReconciliationLine.FindFirst() then begin
            AddExistingLine(Result, BankAccReconciliationLine."Statement No.", BankAccReconciliationLine."Statement Line No.", BankAccReconciliationLine."Transaction Date", BankAccReconciliationLine."Statement Amount", BankAccReconciliationLine.Description);
            Result.Add('payee', BankAccReconciliationLine."Related-Party Name");
            Result.Add('memo', BankAccReconciliationLine."Additional Transaction Info");
            exit(true);
        end;

        PostedPaymentReconLine.SetRange("Bank Account No.", BankAccountNo);
        PostedPaymentReconLine.SetRange("Transaction ID", TransactionId);
        if PostedPaymentReconLine.FindFirst() then begin
            AddExistingLine(Result, PostedPaymentReconLine."Statement No.", PostedPaymentReconLine."Statement Line No.", PostedPaymentReconLine."Transaction Date", PostedPaymentReconLine."Statement Amount", PostedPaymentReconLine.Description);
            Result.Add('payee', PostedPaymentReconLine."Related-Party Name");
            Result.Add('memo', PostedPaymentReconLine."Additional Transaction Info");
            exit(true);
        end;

        BankAccountStatementLine.SetRange("Bank Account No.", BankAccountNo);
        BankAccountStatementLine.SetRange("Transaction ID", TransactionId);
        if BankAccountStatementLine.FindFirst() then begin
            AddExistingLine(Result, BankAccountStatementLine."Statement No.", BankAccountStatementLine."Statement Line No.", BankAccountStatementLine."Transaction Date", BankAccountStatementLine."Statement Amount", BankAccountStatementLine.Description);
            exit(true);
        end;
        exit(false);
    end;

    local procedure AddExistingLine(var Result: JsonObject; StatementNo: Code[20]; LineNo: Integer; TransactionDate: Date; Amount: Decimal; Description: Text)
    begin
        Result.Add('statementNo', StatementNo);
        Result.Add('lineNo', LineNo);
        Result.Add('date', Format(TransactionDate, 0, 9));
        Result.Add('amount', Amount);
        Result.Add('description', Description);
    end;

    local procedure NextLineNo(BankAccReconciliation: Record "Bank Acc. Reconciliation"): Integer
    var
        BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line";
    begin
        BankAccReconciliationLine.SetRange("Statement Type", BankAccReconciliation."Statement Type");
        BankAccReconciliationLine.SetRange("Bank Account No.", BankAccReconciliation."Bank Account No.");
        BankAccReconciliationLine.SetRange("Statement No.", BankAccReconciliation."Statement No.");
        if BankAccReconciliationLine.FindLast() then
            exit(BankAccReconciliationLine."Statement Line No." + 10000);
        exit(10000);
    end;

    local procedure GetText(TransactionObject: JsonObject; FieldKey: Text): Text
    var
        ValueToken: JsonToken;
    begin
        if not TransactionObject.Get(FieldKey, ValueToken) then
            exit('');
        if not ValueToken.IsValue() or ValueToken.AsValue().IsNull() then
            exit('');
        exit(ValueToken.AsValue().AsText());
    end;

    local procedure HasNumber(TransactionObject: JsonObject; FieldKey: Text): Boolean
    var
        ValueToken: JsonToken;
        Amount: Decimal;
    begin
        if not TransactionObject.Get(FieldKey, ValueToken) then
            exit(false);
        if not ValueToken.IsValue() or ValueToken.AsValue().IsNull() then
            exit(false);
        exit(Evaluate(Amount, ValueToken.AsValue().AsText(), 9));
    end;

    local procedure GetDecimal(TransactionObject: JsonObject; FieldKey: Text) Amount: Decimal
    var
        ValueToken: JsonToken;
    begin
        TransactionObject.Get(FieldKey, ValueToken);
        Evaluate(Amount, ValueToken.AsValue().AsText(), 9);
    end;

    local procedure TransactionRef(TransactionIndex: Integer): Text
    begin
        exit(StrSubstNo('Transaction %1', TransactionIndex));
    end;
}
