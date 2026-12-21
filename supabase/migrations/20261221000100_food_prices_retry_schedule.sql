-- 자료 서버가 멈춰 못 받는 날을 대비해 새벽 5시와 5시 30분(한국 시간) 두 번 부른다. 같은 값을 두 번 저장해도 문제없다
select cron.alter_job((select jobid from cron.job where jobname = 'food-prices-daily'), schedule := '0,30 20 * * *');
