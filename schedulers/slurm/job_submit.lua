function slurm_job_submit(job_desc, part_list, submit_uid)
  slurm.log_user("INFO: batchtools test banner, this job will be charged to nobody")
  return slurm.SUCCESS
end

function slurm_job_modify(job_desc, job_rec, part_list, modify_uid)
  return slurm.SUCCESS
end
