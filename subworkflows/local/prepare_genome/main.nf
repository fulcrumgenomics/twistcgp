//
// PREPARE GENOME
//

// Initialize channels based on params or indices that were just built
// For all modules here:
// A when clause condition is defined in the conf/modules.config to determine if the module should be run
// Condition is based on params.step and params.tools
// If and extra condition exists, it's specified in comments

include { GUNZIP } from '../../../modules/nf-core/gunzip/main'
include { BWAMEM3_INDEX } from '../../../modules/nf-core/bwamem3/index/main'
include { SAMTOOLS_FAIDX } from '../../../modules/nf-core/samtools/faidx/main'
include { SAMTOOLS_DICT } from '../../../modules/nf-core/samtools/dict/main'
include { MSISENSORPRO_SCAN } from '../../../modules/nf-core/msisensorpro/scan/main'

workflow PREPARE_GENOME {
    take:
    fasta // channel: [mandatory] fasta
    use_msi_pro // boolean: if true, will run MSISensorPro else MSISensor2

    main:
    versions = channel.empty()

    // Decompress up front: fgumi and riker cannot use a .gz reference with the staged .dict and .fai.
    GUNZIP(fasta.filter { _meta, path -> path.extension == 'gz' })
    ch_fasta = fasta
        .filter { _meta, path -> path.extension != 'gz' }
        .mix(GUNZIP.out.gunzip)
        .collect()

    BWAMEM3_INDEX(ch_fasta)
    // If aligner is bwa-mem
    SAMTOOLS_FAIDX(ch_fasta, [[id: 'no_fai'], []], false)
    SAMTOOLS_DICT(ch_fasta)

    if (use_msi_pro) {
        MSISENSORPRO_SCAN(ch_fasta)
    }
    msi_scan = use_msi_pro
        ? MSISENSORPRO_SCAN.out.list
        : channel.empty()

    // Gather versions of all tools used
    // NB: BWAMEM3_INDEX emits its version via the `versions` topic channel, which is
    // collected globally in workflows/twistcgp.nf, so it is not mixed in here.
    versions = versions.mix(SAMTOOLS_FAIDX.out.versions)

    emit:
    fasta = ch_fasta // channel: [ val(meta), path(uncompressed fasta) ]
    bwa = BWAMEM3_INDEX.out.index.collect() // path: bwa/*
    dict = SAMTOOLS_DICT.out.dict.collect() // path: genome.fasta.dict
    fasta_fai = SAMTOOLS_FAIDX.out.fai.collect() // path: genome.fasta.fai
    msi_scan = msi_scan.collect() // path: genome.msisensor_scan.list
    versions // channel: [ versions.yml ]
}
