Option Compare Database

Private Sub txtSearch_AfterUpdate()
    Forms!frmOrder.Filter = "Ref LIKE '*" & Me!txtSearch & "*'"
    Forms!frmOrder.FilterOn = True
End Sub
