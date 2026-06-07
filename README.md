# srv1.m6i.it 

## backup 
backup of the Rails projects' /data folder and databases is created by a script in the crontab
```
0 3 * * * /root/nightly-backup.sh >> /var/log/nightly-backup.sh 2>&1
```
