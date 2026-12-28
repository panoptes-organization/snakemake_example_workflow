configfile: "config.yaml"


def simulated_failure(wildcards, attempt):
    """1 if this attempt of the sample's HTSeq_count job should fail.

    Testing aids for panoptes, both off by default (see the README):
    simulate_retry fails only the first attempt, simulate_failure every one.
    """
    if wildcards.sample != config["failing_sample"]:
        return 0
    if config["simulate_failure"]:
        return 1
    if config["simulate_retry"] and attempt == 1:
        return 1
    return 0


rule finish:
    input:
        counts=os.path.join(config["output_dir"], "counts.htseq.merged.tsv")

rule samtools_sort:
    input:
        bam=os.path.join(config["input_dir"], "{sample}.bam")
    output:
        bam=os.path.join(config["output_dir"], "{sample}.sorted.bam")
    conda:
        "envs/samtools.yaml"
    threads:    1
    log:
        os.path.join(config["local_log"], "samtools_sort_{sample}.log")
    shell:
        "(samtools sort {input.bam} > {output.bam}) &> {log}"

rule samtools_index:
    input:
        bam=os.path.join(config["output_dir"], "{sample}.sorted.bam")
    output:
        bai=os.path.join(config["output_dir"], "{sample}.sorted.bam.bai")
    conda:
        "envs/samtools.yaml"
    threads:    1
    log:
        os.path.join(config["local_log"], "samtools_index_{sample}.log")
    shell:
        "(samtools index {input.bam} > {output.bai}) &> {log}"

rule HTSeq_count:
    input:
        bam=os.path.join(config["output_dir"], "{sample}.sorted.bam"),
        bai=os.path.join(config["output_dir"], "{sample}.sorted.bam.bai"),
        gtf=config["gtf"]
    output:
        counts=os.path.join(config["output_dir"], "{sample}.htseq.tsv")
    params:
        format="bam",
        order="pos",
        stranded="yes",
        type="exon",
        idattr="gene_id",
        mode="union"
    conda:
        "envs/htseq.yaml"
    threads:    1
    retries: 1 if config["simulate_retry"] or config["simulate_failure"] else 0
    resources:
        simulated_failure=simulated_failure
    log:
        os.path.join(config["local_log"], "HTSeq_count_{sample}.log")
    shell:
        "(if [ {resources.simulated_failure} -eq 1 ]; then \
        echo 'Simulated failure for {wildcards.sample}' >&2; exit 1; fi; \
        htseq-count \
        --format {params.format} \
        --order {params.order} \
        --stranded {params.stranded} \
        --type {params.type} \
        --idattr {params.idattr} \
        --mode {params.mode} \
        {input.bam} {input.gtf} > {output.counts}) &> {log}"

rule merge_results:
    input:
        counts=expand(os.path.join(config["output_dir"], "{sample}.htseq.tsv"), sample=config["samples"])
    output:
        counts=os.path.join(config["output_dir"], "counts.htseq.merged.tsv")
    conda:
        "envs/coreutils.yaml"
    threads:    1
    log:
        os.path.join(config["local_log"], "merge_results.log")
    shell:
        "(paste {input.counts} | grep -v \"^_\" > {output.counts}) &> {log}"
