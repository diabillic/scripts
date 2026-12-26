## install msonline
#  move user out of synced OU, run delta
#  clear ConsistencyGuid -- Set-ADUser -Identity $samaccountname -Clear 'mS-DS-ConsistencyGuid'
#  run function in ISE
#  move user back into synced OU, run delta

## for mailboxes with blank immutableID
# grab objectID, run through GUID2ImmutableID.ps1 "GUID" for immutableID https://github.com/ArnauthNet/GUID2ImmutableID
# remove user from sync
# Set-MSOLUser -UserPrincipalName "365_UPN" -ImmutableID "immutableID value output from script"
# put user back in sync, run delta

#Backup the current ImmutableID of the MSOL Account

Get-MsolUser –UserPrincipalName "AzureAD_UPN" | Select-Object ImmutableId 

#Assign the ImmutableID to the MSOL Account:

Set-MsolUser –UserPrincipalName "AzureAD_UPN" -ImmutableId "output_of_guid2immutableid.ps1”