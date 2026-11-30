export function folderOwner(row, rootsByRepo) {
  return row.tree && row.g ? rootsByRepo.get(row.g.repo) ?? row : row;
}
