Option Compare Database
Option Explicit

' ---- header ----

Private Sub Form_BeforeUpdate(Cancel As Integer)
    Dim cl As Currency, bal As Currency
    If Me.NewRecord Then
        cl = Nz(DLookup("CreditLimit", "Customers", "CustID=" & Me!CustID), 0)
        bal = CustBalance(Me!CustID)
        If cl > 0 And bal + Nz(Me!Total, 0) > cl Then
            Me!Status = "HOLD"
        Else
            Me!Status = "OPEN"
        End If
    End If
End Sub

Public Function CustBalance(id As Long) As Currency
    CustBalance = Nz(DSum("Total", "Orders", "CustID=" & id & " AND Status<>'CANCELLED'"), 0) _
                - Nz(DSum("Amount", "Payments", "CustID=" & id), 0)
End Function

Private Sub cmdCancel_Click()
    If Me!Status = "SHIPPED" Or Me!Status = "CANCELLED" Then
        MsgBox "This order can no longer be cancelled.", vbExclamation
        Exit Sub
    End If
    CurrentDb.Execute "UPDATE Products INNER JOIN OrderLines ON Products.SKU = OrderLines.SKU " & _
                      "SET Products.Stock = Products.Stock + OrderLines.Qty " & _
                      "WHERE OrderLines.OrderID = " & Me!OrderID
    Me!Status = "CANCELLED"
    Me.Dirty = False
End Sub

Private Sub cmdFind_Click()
    DoCmd.OpenForm "frmOrderSearch"
End Sub

' ---- lines (subform frmOrderLines) ----

Private Sub Qty_BeforeUpdate(Cancel As Integer)
    Dim st As Long
    st = Nz(DLookup("Stock", "Products", "SKU='" & Me!SKU & "'"), 0)
    If Me!Qty > st Then
        MsgBox "Not enough in stock (" & st & ").", vbExclamation
        Cancel = True
    End If
End Sub

Private Sub Qty_AfterUpdate()
    Me!UnitPrice = DLookup("Price", "Products", "SKU='" & Me!SKU & "'")
    Me!LineTotal = Round(Me!Qty * Me!UnitPrice * (1 - Me!Discount / 100), 2)
    CurrentDb.Execute "UPDATE Products SET Stock = Stock - " & Me!Qty & " WHERE SKU='" & Me!SKU & "'"
    Call RecalcOrder
End Sub

Private Sub RecalcOrder()
    Forms!frmOrder!Total = Nz(DSum("LineTotal", "OrderLines", "OrderID=" & Forms!frmOrder!OrderID), 0)
End Sub
