# criar-usuarios.ps1
# Cria usuarios no Active Directory a partir de um CSV e adiciona cada um ao grupo do seu setor.
# Uso: execute no controlador de dominio (PowerShell como administrador):
#   C:\Scripts\criar-usuarios.ps1
# A senha inicial e pedida na hora e nao fica gravada no script.
# Cada usuario e obrigado a trocar a senha no primeiro login.

$senha = Read-Host "Senha inicial" -AsSecureString
$ou = "OU=Usuarios,OU=LAB,DC=lab,DC=local"

Import-Csv C:\Scripts\usuarios.csv | ForEach-Object {
    try {
        New-ADUser -Name "$($_.Nome) $($_.Sobrenome)" `
            -GivenName $_.Nome -Surname $_.Sobrenome `
            -SamAccountName $_.Login `
            -UserPrincipalName "$($_.Login)@lab.local" `
            -Department $_.Setor -Path $ou `
            -AccountPassword $senha -ChangePasswordAtLogon $true -Enabled $true `
            -ErrorAction Stop
        Add-ADGroupMember -Identity "GRP-$($_.Setor)" -Members $_.Login -ErrorAction Stop
        Write-Host "OK: $($_.Login) ($($_.Setor))" -ForegroundColor Green
    }
    catch {
        Write-Host "ERRO: $($_.Login) - $($_.Exception.Message)" -ForegroundColor Red
    }
}
