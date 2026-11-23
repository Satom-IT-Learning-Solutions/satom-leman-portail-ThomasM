#!/usr/bin/env bash
# Sprint 01 : VPC, sous-réseaux, journaux de flux
source "$(dirname "$0")/lib.sh"
VPC=$(sortie vpc VpcId); C=$(param CidrVpc); B=${C%.0.0/16}
verifie T01.1 "VPC à la bonne plage" "$C" "$(aws ec2 describe-vpcs --vpc-ids "$VPC" --query 'Vpcs[0].CidrBlock' --output text)"
verifie T01.2 "Noms DNS des instances activés" "True" "$(aws ec2 describe-vpc-attribute --vpc-id "$VPC" --attribute enableDnsHostnames --query 'EnableDnsHostnames.Value' --output text)"
mapfile -t AZ < <(aws ec2 describe-availability-zones --query 'AvailabilityZones[?State==`available`].ZoneName' --output text | tr '\t' '\n')
for s in "SubPublic1a $B.1.0/24 ${AZ[0]}" "SubPublic1b $B.5.0/24 ${AZ[1]}" "SubPrive1a $B.2.0/24 ${AZ[0]}" "SubPrive1b $B.6.0/24 ${AZ[1]}"; do
  set -- $s
  verifie "T01.3" "$1 : plage et zone" "$2 $3" "$(aws ec2 describe-subnets --subnet-ids "$(sortie vpc "$1")" --query 'Subnets[0].[CidrBlock,AvailabilityZone]' --output text | tr '\t' ' ')"
done
verifie T01.4 "Aucune IP publique automatique" "0" "$(aws ec2 describe-subnets --filters Name=vpc-id,Values="$VPC" --query 'length(Subnets[?MapPublicIpOnLaunch])' --output text)"
verifie T01.5 "Journal de flux actif, tout le trafic" "ACTIVE ALL" "$(aws ec2 describe-flow-logs --filter Name=resource-id,Values="$VPC" --query 'FlowLogs[0].[FlowLogStatus,TrafficType]' --output text | tr '\t' ' ')"
LG=$(aws logs describe-log-groups --log-group-name-prefix "/satom/${ENV}/vpc-TM/flux" --query 'logGroups[0].[retentionInDays,kmsKeyId!=`null`]' --output text | tr '\t' ' ')
verifie T01.6 "Journaux chiffrés KMS, conservés 365 jours" "365 True" "$LG"
verifie T01.7 "Tags obligatoires sur le VPC" "Environnement=${ENV} Equipe=TM Module=01 Projet=SatomCloudNetwork" \
  "$(aws ec2 describe-vpcs --vpc-ids "$VPC" --query 'Vpcs[0].Tags[?contains([`Projet`,`Equipe`,`Environnement`,`Module`],Key)].[Key,Value]' --output text | sort | tr '\t' '=' | tr '\n' ' ' | sed 's/ $//')"
