@echo off
setlocal
cd /d "%~dp0"
title Khana Tally
echo Khana Tally - keep this window open while using the app.
echo Press Enter for offline portions, or paste an OpenAI API key to use GPT for meals.
echo GPT sends meal descriptions to OpenAI and can incur API charges.
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $url='http://127.0.0.1:43126'; $live=$null; try{$live=Invoke-RestMethod -Uri ($url+'/status') -TimeoutSec 2}catch{}; if($live.configured){Start-Process $url;exit}; if(!$env:OPENAI_API_KEY){$secure=Read-Host -Prompt 'API key (hidden, optional)' -AsSecureString; if($secure.Length){$env:OPENAI_API_KEY=[System.Net.NetworkCredential]::new('', $secure).Password.Trim()}}; if($live -and !$env:OPENAI_API_KEY){Start-Process $url;exit}; $opts=@(); if($env:OPENAI_API_KEY -and (Read-Host -Prompt 'Enable iPhone pairing on your private Wi-Fi? [y/N]') -eq 'y'){$opts+='--pair'}; if($live){Invoke-RestMethod -Uri ($url+'/switch-to-gpt') -Method Post -Headers @{'X-Khana-Launch'='local'} | Out-Null; Start-Sleep -Milliseconds 400}; $env:KHANA_OPEN_BROWSER='yes'; node helper/server.cjs @opts"
if errorlevel 1 pause
