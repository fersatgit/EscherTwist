data import
  library kernel,'KERNEL32.DLL',\
          user,'USER32.DLL',\
          gdi,'GDI32.DLL',\
          comctl,'COMCTL32.DLL'

  import kernel,\
         WaitForMultipleObjects,'WaitForMultipleObjects',\
         GetSystemInfo,'GetSystemInfo',\
         VirtualAlloc,'VirtualAlloc',\
         VirtualFree,'VirtualFree',\
         CreateThread,'CreateThread'

  import user,\
         DialogBoxIndirectParamW,'DialogBoxIndirectParamW',\
         GetClientRect,'GetClientRect',\
         MoveWindow,'MoveWindow',\
         SendMessageW,'SendMessageW',\
         GetDlgItem,'GetDlgItem',\
         MessageBoxW,'MessageBoxW',\
         GetDC,'GetDC',\
         ValidateRect,'ValidateRect',\
         InvalidateRect,'InvalidateRect',\
         EndDialog,'EndDialog'

  import gdi,\
         StretchDIBits,'StretchDIBits',\
         SetStretchBltMode,'SetStretchBltMode',\
         BitBlt,'BitBlt',\
         DeleteDC,'DeleteDC'

  import comctl,\
         InitCommonControls,'InitCommonControls'
end data